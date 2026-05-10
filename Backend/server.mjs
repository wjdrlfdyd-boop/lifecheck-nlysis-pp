import http from "node:http";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

loadLocalEnv();

const port = Number(process.env.PORT || 8787);
const maxRequestBytes = Number(process.env.MAX_REQUEST_BYTES || 8 * 1024 * 1024);
const rateLimitWindowMs = Number(process.env.RATE_LIMIT_WINDOW_MS || 60_000);
const rateLimitMax = Number(process.env.RATE_LIMIT_MAX || 40);
const rateLimitBuckets = new Map();

const server = http.createServer(async (request, response) => {
  try {
    if (request.method === "GET" && request.url === "/") {
      sendJSON(response, 200, {
        ok: true,
        service: "lifecheck-analysis",
        health: "/health",
        analyzeMeal: "/analyze-meal"
      });
      return;
    }

    if (request.method === "GET" && request.url === "/health") {
      sendJSON(response, 200, {
        ok: true,
        service: "lifecheck-analysis",
        providers: providerReadiness()
      });
      return;
    }

    if (request.method === "GET" && request.url?.startsWith("/analyze-meal")) {
      sendJSON(response, 200, {
        ok: true,
        service: "lifecheck-analysis",
        endpoint: "/analyze-meal",
        usage: "The iOS app sends POST requests with meal photo data to this endpoint.",
        health: "/health"
      });
      return;
    }

    const authError = validateAuth(request);
    if (authError) {
      sendError(response, 401, "unauthorized", authError);
      return;
    }

    const rateError = validateRateLimit(request);
    if (rateError) {
      sendError(response, 429, "rate_limited", rateError);
      return;
    }

    if (request.method !== "POST" || !request.url?.startsWith("/analyze-meal")) {
      sendError(response, 404, "not_found", "Unknown endpoint.");
      return;
    }

    const payload = await readJSON(request, maxRequestBytes);
    const result = await analyzeMeal(payload);
    sendJSON(response, 200, result);
  } catch (error) {
    const statusCode = error.statusCode || 500;
    sendError(response, statusCode, error.code || "analysis_failed", error.publicMessage || "Meal analysis failed.");
  }
});

server.listen(port, () => {
  console.log(`LifeCheck analysis backend listening on http://localhost:${port}`);
});

process.on("SIGTERM", shutdown);
process.on("SIGINT", shutdown);

function shutdown() {
  server.close(() => {
    process.exit(0);
  });
}

async function analyzeMeal(payload) {
  const hint = normalizeText(payload?.hint) || "식탁 전체";
  const vision = await recognizeFoods(payload?.imageBase64, hint);
  const primaryName = vision.foods[0]?.name || hint;
  const localCandidates = buildLocalCandidates(primaryName);

  const nutritionMatch = await searchNutrition(primaryName);
  const imageURLs = await searchImages(primaryName, localCandidates.map((candidate) => candidate.title));

  const candidates = localCandidates.map((candidate, index) => {
    const nutrition = index === 0 && nutritionMatch?.nutrition ? nutritionMatch.nutrition : candidate.nutrition;
    const verification = index === 0
      ? verificationFor(nutritionMatch, candidate, { visionLive: vision.live, imageLive: imageURLs.length > 0 })
      : candidate.verification;
    return {
      id: candidate.id,
      title: index === 0 && nutritionMatch?.title ? nutritionMatch.title : candidate.title,
      subtitle: index === 0 ? verification.subtitle : "비슷한 음식 후보",
      confidence: index === 0 ? verification.confidence : candidate.confidence,
      verificationStatus: verification.status,
      verificationNote: verification.note,
      imageURL: imageURLs[index] || candidate.imageURL,
      nutrition
    };
  });

  return {
    selectedCandidateID: candidates[0]?.id,
    candidates: candidates.slice(0, 4),
    detectedFoods: vision.foods,
    sourceStatuses: [
      vision.status,
      nutritionMatch?.status || status("nutrition", "영양 DB", "음식명에 딱 맞는 DB 항목이 없어 1인분 기준값으로 보완했어요.", "fallback"),
      imageURLs.length > 0
        ? status("images", "유사 이미지", "음식명으로 웹 사진 후보를 찾았어요.", "live")
        : status("images", "유사 이미지", "이미지 검색 연결이 없어 대표 사진으로 보완했어요.", "fallback")
    ],
    evidenceSummary: "음식 인식, 영양 DB, 유사 이미지 후보를 서버에서 비교한 추정값입니다.",
    usedFallback: !vision.live || !nutritionMatch?.live || imageURLs.length === 0
  };
}

async function recognizeFoods(imageBase64, hint) {
  const openAIResult = await recognizeFoodsWithOpenAI(imageBase64, hint);
  if (openAIResult) {
    return openAIResult;
  }

  const endpoint = process.env.AI_VISION_ENDPOINT;
  const apiKey = process.env.AI_VISION_API_KEY;
  if (endpoint && apiKey && imageBase64) {
    try {
      const upstream = await fetch(endpoint, {
        method: "POST",
        headers: {
          "content-type": "application/json",
          authorization: `Bearer ${apiKey}`
        },
        body: JSON.stringify({
          imageBase64,
          hint,
          locale: "ko-KR",
          task: "food_detection"
        }),
        signal: AbortSignal.timeout(8000)
      });
      if (upstream.ok) {
        const decoded = await upstream.json();
        const foods = mapVisionFoods(decoded);
        if (foods.length > 0) {
          return {
            live: true,
            foods,
            status: status("vision", "AI 분석", "촬영 사진에서 음식 후보와 1인분 구성을 추론했어요.", "live")
          };
        }
      }
    } catch (error) {
      console.warn("vision fallback", error.message);
    }
  }

  return {
    live: false,
    foods: localRecognizedFoods(hint),
    status: status("vision", "AI 분석", "AI 비전 연결이 없거나 응답이 맞지 않아 서버 기준값으로 보완했어요.", "fallback")
  };
}

async function recognizeFoodsWithOpenAI(imageBase64, hint) {
  const apiKey = process.env.OPENAI_API_KEY;
  if (!apiKey || !imageBase64) {
    return null;
  }

  const model = process.env.OPENAI_VISION_MODEL || "gpt-4.1-mini";
  const prompt = [
    "You are the food vision recognizer for a Korean calorie tracking app.",
    "Analyze the meal photo and return JSON only.",
    "Detect single foods, Korean table settings, side dishes, drinks, and mixed meals.",
    "Estimate typical one-person portions when the full table is photographed.",
    "Use Korean food names when the food is Korean.",
    "Schema: {\"foods\":[{\"name\":\"string\",\"portion\":\"string\",\"confidence\":0.0}]}",
    `User hint: ${hint}`
  ].join("\n");

  try {
    const upstream = await fetch("https://api.openai.com/v1/responses", {
      method: "POST",
      headers: {
        "content-type": "application/json",
        authorization: `Bearer ${apiKey}`
      },
      body: JSON.stringify({
        model,
        input: [
          {
            role: "user",
            content: [
              { type: "input_text", text: prompt },
              { type: "input_image", image_url: `data:image/jpeg;base64,${imageBase64}`, detail: "low" }
            ]
          }
        ],
        max_output_tokens: 600
      }),
      signal: AbortSignal.timeout(10_000)
    });

    if (!upstream.ok) {
      console.warn("openai vision fallback", upstream.status);
      return null;
    }

    const decoded = await upstream.json();
    const foods = mapVisionFoods(parseOpenAIJSON(decoded));
    if (foods.length === 0) {
      return null;
    }

    return {
      live: true,
      foods,
      status: status("vision", "AI 분석", "촬영 사진을 AI가 보고 음식 후보와 1인분 구성을 추론했어요.", "live")
    };
  } catch (error) {
    console.warn("openai vision fallback", error.message);
    return null;
  }
}

async function searchNutrition(foodName) {
  const korean = await searchKoreanNutrition(foodName);
  if (korean) {
    return korean;
  }
  return searchUSDANutrition(foodName);
}

async function searchKoreanNutrition(foodName) {
  const endpoint = process.env.MFDS_NUTRITION_API_URL;
  const apiKey = process.env.MFDS_NUTRITION_API_KEY;
  if (!endpoint || !apiKey || !isLikelyKoreanFood(foodName)) {
    return null;
  }

  try {
    const url = new URL(endpoint);
    url.searchParams.set("serviceKey", apiKey);
    url.searchParams.set("desc_kor", foodName);
    url.searchParams.set("pageNo", "1");
    url.searchParams.set("numOfRows", "5");
    const upstream = await fetch(url, { signal: AbortSignal.timeout(7000) });
    if (!upstream.ok) {
      return null;
    }
    const text = await upstream.text();
    const item = extractFirstNutritionLikeItem(text);
    if (!item) {
      return null;
    }
    return {
      live: true,
      title: item.name || foodName,
      nutrition: {
        calories: numberFrom(item.calories, 560),
        carbs: numberFrom(item.carbs, 68),
        protein: numberFrom(item.protein, 26),
        fat: numberFrom(item.fat, 20),
        ingredients: "식품의약품안전처 식품영양성분 DB 검색 결과",
        seasonings: "공공 영양 DB 기준",
        sourceSummary: "식품의약품안전처 식품영양성분 DB 우선 매칭 추정값입니다.",
        dishBreakdown: []
      },
      status: status("nutrition", "영양 DB", "한국 음식 DB에서 가까운 영양값을 확인했어요.", "live")
    };
  } catch (error) {
    console.warn("mfds nutrition fallback", error.message);
    return {
      live: false,
      status: status("nutrition", "영양 DB", "한국 음식 DB 응답이 불안정해 USDA 또는 서버 기준값으로 보완했어요.", "failed")
    };
  }
}

async function searchUSDANutrition(foodName) {
  const apiKey = process.env.USDA_FDC_API_KEY;
  if (!apiKey) {
    return null;
  }

  try {
    const url = new URL("https://api.nal.usda.gov/fdc/v1/foods/search");
    url.searchParams.set("api_key", apiKey);
    url.searchParams.set("query", normalizedSearchQuery(foodName));
    url.searchParams.set("pageSize", "8");
    const upstream = await fetch(url, { signal: AbortSignal.timeout(7000) });
    if (!upstream.ok) {
      return null;
    }
    const decoded = await upstream.json();
    const foods = decoded.foods || [];
    if (foods.length === 0) {
      return null;
    }
    const scored = foods
      .map((food) => ({ food, score: scoreNutritionMatch(foodName, food) }))
      .sort((a, b) => b.score - a.score);
    const best = scored[0];
    const expected = expectedNutritionRange(foodName);
    const calories = nutrient(best.food, "Energy", "1008");
    const inRange = calories >= expected.minCalories && calories <= expected.maxCalories;
    const shouldUseUSDA = best.score >= 0.58 && inRange;

    if (!shouldUseUSDA) {
      return {
        live: false,
        title: foodName,
        nutrition: null,
        score: best.score,
        status: status("nutrition", "영양 DB", "DB 후보가 음식명/1인분 범위와 완전히 맞지 않아 확인 필요로 표시했어요.", "fallback")
      };
    }

    const food = best.food;
    return {
      live: true,
      title: food.description || foodName,
      score: best.score,
      nutrition: {
        calories,
        carbs: nutrient(food, "Carbohydrate, by difference", "1005"),
        protein: nutrient(food, "Protein", "1003"),
        fat: nutrient(food, "Total lipid (fat)", "1004"),
        ingredients: food.ingredients || "USDA FoodData Central 검색 결과",
        seasonings: "USDA 음식/제품 데이터 기준",
        sourceSummary: `USDA FoodData Central 영양 DB 기준 추정값입니다. 매칭 점수 ${Math.round(best.score * 100)}%.`,
        dishBreakdown: []
      },
      status: status("nutrition", "영양 DB", "USDA FoodData Central에서 가까운 영양값을 확인했어요.", "live")
    };
  } catch (error) {
    console.warn("usda nutrition fallback", error.message);
    return {
      live: false,
      status: status("nutrition", "영양 DB", "USDA 응답이 불안정해 서버 기준값으로 보완했어요.", "failed")
    };
  }
}

async function searchImages(primaryName, candidateNames) {
  const key = process.env.GOOGLE_CUSTOM_SEARCH_KEY;
  const cx = process.env.GOOGLE_CUSTOM_SEARCH_CX;
  if (!key || !cx) {
    return [];
  }

  const query = `${normalizedSearchQuery(primaryName)} food photo`;
  try {
    const url = new URL("https://www.googleapis.com/customsearch/v1");
    url.searchParams.set("key", key);
    url.searchParams.set("cx", cx);
    url.searchParams.set("q", query);
    url.searchParams.set("searchType", "image");
    url.searchParams.set("imgType", "photo");
    url.searchParams.set("safe", "active");
    url.searchParams.set("num", "8");
    const upstream = await fetch(url, { signal: AbortSignal.timeout(7000) });
    if (!upstream.ok) {
      return [];
    }
    const decoded = await upstream.json();
    const urls = [...new Set((decoded.items || []).map((item) => item.link).filter(Boolean))];
    return candidateNames.slice(0, 4).map((_, index) => urls[index]).filter(Boolean);
  } catch (error) {
    console.warn("image search fallback", error.message);
    return [];
  }
}

function buildLocalCandidates(foodName) {
  const lower = foodName.toLowerCase();
  const titles = lower.includes("식탁") || lower.includes("상차림") || lower.includes("전체")
    ? ["한식 1인 상차림", "일본 라멘 정식", "마르게리타 피자", "타이 팟타이"]
    : isDrinkName(lower) ? ["콜라", "오렌지 주스", "아메리카노", "우유"]
    : lower.includes("타코") ? ["타코", "브리또 볼", "케밥 플레이트", "팔라펠 샐러드"]
    : lower.includes("라멘") ? ["일본 라멘", "초밥 세트", "돈카츠 정식", "우동"]
    : lower.includes("피자") ? ["마르게리타 피자", "페퍼로니 피자", "치킨 피자", "고구마 피자"]
    : lower.includes("파스타") ? ["토마토 파스타", "크림 파스타", "알리오 올리오", "해산물 파스타"]
    : [foodName, "비빔밥", "일본 라멘", "마르게리타 피자"];

  return titles.map((title, index) => ({
    id: `candidate-${index + 1}`,
    title,
    confidence: Math.max(0.58, 0.92 - index * 0.09),
    verification: {
      status: index === 0 ? "confident" : "review",
      subtitle: index === 0 ? "자동 선택 후보" : "비슷한 음식 후보",
      note: index === 0 ? "사진 후보와 음식명 기준으로 가장 가까운 후보예요." : "사용자가 확인하면 더 정확해져요.",
      confidence: Math.max(0.58, 0.92 - index * 0.09)
    },
    imageURL: fallbackImage(title),
    nutrition: localNutrition(title)
  }));
}

function localRecognizedFoods(hint) {
  const lower = hint.toLowerCase();
  if (lower.includes("식탁") || lower.includes("전체") || lower.includes("상차림")) {
    return [
      { name: "한식 1인 상차림", portion: "평균 1인분", confidence: 0.91 },
      { name: "밥", portion: "2/3~1공기", confidence: 0.86 },
      { name: "국 또는 찌개", portion: "1/2~1그릇", confidence: 0.8 },
      { name: "김치", portion: "작은 접시", confidence: 0.78 },
      { name: "김", portion: "3~5장", confidence: 0.72 },
      { name: "콩나물무침", portion: "작은 접시", confidence: 0.7 },
      { name: "나물류", portion: "작은 접시", confidence: 0.66 },
      { name: "삼겹살", portion: "4~6점", confidence: 0.64 },
      { name: "음료", portion: "1컵 또는 1캔", confidence: 0.58 }
    ];
  }
  if (isDrinkName(lower)) {
    return [{ name: drinkDisplayName(lower), portion: "1컵 또는 1캔", confidence: 0.82 }];
  }
  return [{ name: hint, portion: "평균 1인분", confidence: 0.88 }];
}

function localNutrition(title) {
  const lower = title.toLowerCase();
  if (lower.includes("상차림")) {
    const dishBreakdown = [
      { name: "밥", portion: "공기밥 2/3~1공기", calories: 285, carbs: 63, protein: 5, fat: 1 },
      { name: "국 또는 찌개", portion: "1/2~1그릇", calories: 140, carbs: 14, protein: 10, fat: 5 },
      { name: "김치", portion: "작은 반찬 접시", calories: 35, carbs: 7, protein: 2, fat: 0 },
      { name: "김", portion: "3~5장", calories: 20, carbs: 2, protein: 2, fat: 1 },
      { name: "콩나물무침", portion: "작은 반찬 접시", calories: 45, carbs: 6, protein: 3, fat: 2 },
      { name: "나물류", portion: "작은 반찬 접시", calories: 55, carbs: 7, protein: 3, fat: 2 },
      { name: "장조림", portion: "반찬 4~5조각", calories: 170, carbs: 9, protein: 20, fat: 7 },
      { name: "계란말이", portion: "3조각", calories: 180, carbs: 5, protein: 13, fat: 12 },
      { name: "삼겹살", portion: "4~6점", calories: 430, carbs: 0, protein: 25, fat: 36 },
      { name: "음료", portion: "물/차가 아니면 1컵 기준", calories: 95, carbs: 24, protein: 0, fat: 0 }
    ];
    return sumDishes(title, dishBreakdown);
  }
  if (isDrinkName(lower)) {
    return drinkNutrition(lower, title);
  }
  if (lower.includes("타코") || lower.includes("브리또") || lower.includes("케밥")) {
    return baseNutrition(title, 680, 72, 34, 28, "또르티야/빵, 고기 또는 콩, 채소, 치즈, 살사", "살사, 사워크림, 향신료", "멕시칸/세계 음식 1인분 기준 추정값입니다.");
  }
  if (lower.includes("라멘")) return baseNutrition(title, 780, 92, 34, 30, "면, 육수, 차슈, 달걀, 파", "간장/된장 베이스, 향미유", "일본 라멘 1그릇 기준 추정값입니다.");
  if (lower.includes("피자")) return baseNutrition(title, 860, 98, 34, 36, "도우, 토마토소스, 치즈, 토핑", "올리브오일, 허브", "피자 2~3조각 기준 추정값입니다.");
  if (lower.includes("파스타")) return baseNutrition(title, 720, 108, 28, 20, "파스타면, 소스, 올리브오일", "마늘, 소금, 후추", "파스타 1접시 기준 추정값입니다.");
  if (lower.includes("비빔밥")) return baseNutrition("비빔밥", 640, 92, 24, 19, "밥, 나물, 달걀, 소고기", "고추장, 참기름", "비빔밥 1인분 기준 추정값입니다.");
  return baseNutrition(title, 560, 68, 26, 20, "주재료, 곡류 또는 면류, 단백질 재료, 채소", "소금, 간장 또는 소스류", "서버 기준 1인분 추정값입니다.");
}

function baseNutrition(title, calories, carbs, protein, fat, ingredients, seasonings, sourceSummary) {
  return { calories, carbs, protein, fat, ingredients, seasonings, sourceSummary, dishBreakdown: [] };
}

function sumDishes(title, dishBreakdown) {
  return {
    calories: dishBreakdown.reduce((sum, dish) => sum + dish.calories, 0),
    carbs: dishBreakdown.reduce((sum, dish) => sum + dish.carbs, 0),
    protein: dishBreakdown.reduce((sum, dish) => sum + dish.protein, 0),
    fat: dishBreakdown.reduce((sum, dish) => sum + dish.fat, 0),
    ingredients: dishBreakdown.map((dish) => `${dish.name}(${dish.portion})`).join(", "),
    seasonings: "사진 속 음식 종류별 평균 양념/소스 기준",
    sourceSummary: "식탁 전체 사진을 1인분 평균 섭취량으로 나누어 자동 분류한 추정값입니다.",
    dishBreakdown
  };
}

function mapVisionFoods(decoded) {
  const items = decoded.foods || decoded.detectedFoods || [];
  const mapped = items
    .map((item) => ({
      name: normalizeText(item.name),
      portion: normalizeText(item.portion) || "평균 1인분",
      confidence: clamp(Number(item.confidence || 0.84), 0.1, 1)
    }))
    .filter((item) => item.name);
  if (mapped.length > 0) return mapped;
  if (decoded.foodName) {
    return [{ name: decoded.foodName, portion: "평균 1인분", confidence: clamp(Number(decoded.confidence || 0.84), 0.1, 1) }];
  }
  return [];
}

function parseOpenAIJSON(decoded) {
  const directText = decoded.output_text;
  if (directText) {
    return parseJSONText(directText);
  }

  const contentTexts = [];
  for (const outputItem of decoded.output || []) {
    for (const contentItem of outputItem.content || []) {
      if (contentItem.type === "output_text" && contentItem.text) {
        contentTexts.push(contentItem.text);
      }
    }
  }

  return parseJSONText(contentTexts.join("\n"));
}

function parseJSONText(text) {
  const normalized = normalizeText(text)
    .replace(/^```json\s*/i, "")
    .replace(/^```\s*/i, "")
    .replace(/```$/i, "")
    .trim();
  if (!normalized) {
    return {};
  }

  try {
    return JSON.parse(normalized);
  } catch {
    const start = normalized.indexOf("{");
    const end = normalized.lastIndexOf("}");
    if (start >= 0 && end > start) {
      try {
        return JSON.parse(normalized.slice(start, end + 1));
      } catch {
        return {};
      }
    }
    return {};
  }
}

function normalizedSearchQuery(foodName) {
  const lower = foodName.toLowerCase();
  if (lower.includes("한식") || lower.includes("상차림") || lower.includes("밥") || lower.includes("국") || lower.includes("반찬")) return "Korean meal rice soup side dishes";
  if (isDrinkName(lower)) return `${drinkEnglishQuery(lower)} beverage`;
  if (lower.includes("비빔밥")) return "bibimbap";
  if (lower.includes("라멘")) return "japanese ramen";
  if (lower.includes("초밥") || lower.includes("스시")) return "sushi set";
  if (lower.includes("돈카츠")) return "tonkatsu meal";
  if (lower.includes("짜장")) return "jajangmyeon";
  if (lower.includes("팟타이")) return "pad thai";
  if (lower.includes("쌀국수")) return "pho noodle soup";
  if (lower.includes("타코")) return "taco";
  if (lower.includes("브리또")) return "burrito bowl";
  if (lower.includes("피자")) return "pizza";
  if (lower.includes("파스타")) return "pasta";
  if (lower.includes("버거")) return "hamburger";
  if (lower.includes("치킨")) return "fried chicken";
  return foodName;
}

function fallbackImage(foodName) {
  const lower = foodName.toLowerCase();
  const file = lower.includes("타코") ? "001_Tacos_de_carnitas%2C_carne_asada_y_al_pastor.jpg"
    : lower.includes("브리또") ? "Burrito.JPG"
    : lower.includes("케밥") ? "Doner_Kebab%2C_Berlin%2C_2010_%2801%29.jpg"
    : lower.includes("팔라펠") ? "Falafel_salad.jpg"
    : lower.includes("라멘") ? "Shoyu_Ramen.jpg"
    : lower.includes("피자") ? "Eq_it-na_pizza-margherita_sep2005_sml.jpg"
    : lower.includes("파스타") ? "Spaghetti_al_Pomodoro.JPG"
    : isDrinkName(lower) ? "Soft_drink_in_glass.jpg"
    : lower.includes("비빔밥") || lower.includes("상차림") ? "Korean_cuisine-Bibimbap-08.jpg"
    : "Korean_cuisine-Bibimbap-08.jpg";
  return `https://commons.wikimedia.org/wiki/Special:Redirect/file/${file}`;
}

function nutrient(food, name, number) {
  const nutrients = food.foodNutrients || [];
  const exactNumber = nutrients.find((item) => String(item.nutrientNumber) === String(number));
  const energyKcal = name === "Energy"
    ? nutrients.find((item) => item.nutrientName === "Energy" && String(item.unitName || "").toUpperCase() === "KCAL")
    : null;
  const value = exactNumber?.value ?? energyKcal?.value ?? nutrients.find((item) => item.nutrientName === name)?.value;
  return Number(value || 0);
}

function isDrinkName(lower) {
  return lower.includes("음료") || lower.includes("콜라") || lower.includes("사이다") || lower.includes("주스") || lower.includes("쥬스") || lower.includes("커피") || lower.includes("아메리카노") || lower.includes("라떼") || lower.includes("우유") || lower.includes("제로");
}

function drinkDisplayName(lower) {
  if (lower.includes("제로")) return "제로 음료";
  if (lower.includes("콜라")) return "콜라";
  if (lower.includes("사이다")) return "사이다";
  if (lower.includes("주스") || lower.includes("쥬스")) return "과일 주스";
  if (lower.includes("라떼")) return "라떼";
  if (lower.includes("커피") || lower.includes("아메리카노")) return "아메리카노";
  if (lower.includes("우유")) return "우유";
  return "음료";
}

function drinkEnglishQuery(lower) {
  if (lower.includes("제로")) return "zero calorie soda";
  if (lower.includes("콜라")) return "cola";
  if (lower.includes("사이다")) return "lemon lime soda";
  if (lower.includes("주스") || lower.includes("쥬스")) return "fruit juice";
  if (lower.includes("라떼")) return "caffe latte";
  if (lower.includes("커피") || lower.includes("아메리카노")) return "black coffee";
  if (lower.includes("우유")) return "milk";
  return "drink";
}

function drinkNutrition(lower, title) {
  if (lower.includes("제로")) return baseNutrition("제로 음료", 5, 1, 0, 0, "탄산수, 감미료", "무설탕 음료 기준", "제로 음료 1캔 기준 추정값입니다.");
  if (lower.includes("커피") || lower.includes("아메리카노")) return baseNutrition("아메리카노", 10, 2, 0, 0, "커피, 물", "시럽 없음 기준", "아메리카노 1잔 기준 추정값입니다.");
  if (lower.includes("라떼")) return baseNutrition("라떼", 180, 18, 9, 7, "우유, 에스프레소", "시럽 없음 기준", "라떼 1잔 기준 추정값입니다.");
  if (lower.includes("우유")) return baseNutrition("우유", 130, 10, 7, 7, "우유", "일반 우유 기준", "우유 1컵 기준 추정값입니다.");
  if (lower.includes("주스") || lower.includes("쥬스")) return baseNutrition("과일 주스", 120, 28, 1, 0, "과일 주스", "가당 여부에 따라 차이", "과일 주스 1컵 기준 추정값입니다.");
  if (lower.includes("사이다")) return baseNutrition("사이다", 150, 38, 0, 0, "탄산수, 당류", "일반 탄산음료 기준", "사이다 1캔 기준 추정값입니다.");
  if (lower.includes("콜라")) return baseNutrition("콜라", 140, 39, 0, 0, "탄산수, 당류", "일반 탄산음료 기준", "콜라 1캔 기준 추정값입니다.");
  return baseNutrition(title, 95, 24, 0, 0, "음료", "당류 포함 가능", "음료 1컵 기준 추정값입니다.");
}

function verificationFor(nutritionMatch, localCandidate, providerState = {}) {
  const hasPhotoEvidence = providerState.visionLive || providerState.imageLive;
  if (nutritionMatch?.live && nutritionMatch.score >= 0.72 && hasPhotoEvidence) {
    return {
      status: "confident",
      subtitle: "확실함",
      note: "사진 근거와 영양 DB 범위가 함께 맞아요.",
      confidence: clamp(Math.max(localCandidate.confidence, nutritionMatch.score), 0.1, 0.96)
    };
  }
  if (nutritionMatch?.live) {
    return {
      status: "review",
      subtitle: "확인 필요",
      note: hasPhotoEvidence
        ? "DB 결과는 찾았지만 음식 종류나 1인분 기준을 한 번 확인하세요."
        : "영양 DB는 찾았지만 사진 근거가 부족해 후보를 확인하세요.",
      confidence: clamp(Math.min(localCandidate.confidence, nutritionMatch.score), 0.52, 0.82)
    };
  }
  return {
    status: "review",
    subtitle: "확인 필요",
    note: "영양 DB가 정확히 맞지 않아 앱 기준값으로 보완했어요.",
    confidence: Math.min(localCandidate.confidence, 0.78)
  };
}

function scoreNutritionMatch(foodName, food) {
  const query = normalizedSearchQuery(foodName).toLowerCase();
  const description = normalizeText(food.description).toLowerCase();
  const ingredients = normalizeText(food.ingredients).toLowerCase();
  const haystack = `${description} ${ingredients}`;
  const tokens = query.split(/\s+/).filter((token) => token.length > 2);
  const tokenHits = tokens.filter((token) => haystack.includes(token)).length;
  let score = tokens.length ? tokenHits / tokens.length : 0.35;

  const family = foodFamily(foodName);
  if (family.keywords.some((keyword) => haystack.includes(keyword))) score += 0.28;
  if (family.badWords.some((keyword) => haystack.includes(keyword))) score -= 0.38;
  if (description.includes("restaurant") || description.includes("taco bell") || description.includes("fast food")) score -= 0.12;

  const calories = nutrient(food, "Energy", "1008");
  const range = expectedNutritionRange(foodName);
  if (calories >= range.minCalories && calories <= range.maxCalories) score += 0.18;
  if (calories > 0 && calories < range.minCalories * 0.45) score -= 0.28;
  if (calories > range.maxCalories * 1.4) score -= 0.18;

  return clamp(score, 0, 1);
}

function foodFamily(foodName) {
  const lower = foodName.toLowerCase();
  if (lower.includes("타코")) return { keywords: ["taco", "tortilla", "mexican"], badWords: ["salad", "sauce", "seasoning", "shell only"] };
  if (lower.includes("피자")) return { keywords: ["pizza", "crust", "mozzarella"], badWords: ["sauce", "topping only"] };
  if (lower.includes("파스타")) return { keywords: ["pasta", "spaghetti", "noodle"], badWords: ["sauce"] };
  if (lower.includes("라멘")) return { keywords: ["ramen", "noodle", "soup"], badWords: ["dry mix", "seasoning"] };
  if (lower.includes("비빔밥")) return { keywords: ["bibimbap", "rice", "korean"], badWords: ["sauce"] };
  if (lower.includes("버거") || lower.includes("햄버거")) return { keywords: ["burger", "hamburger", "bun"], badWords: ["patty only", "sauce"] };
  return { keywords: normalizedSearchQuery(foodName).toLowerCase().split(/\s+/), badWords: ["sauce", "seasoning"] };
}

function expectedNutritionRange(foodName) {
  const lower = foodName.toLowerCase();
  if (lower.includes("타코")) return { minCalories: 280, maxCalories: 950 };
  if (lower.includes("피자")) return { minCalories: 450, maxCalories: 1200 };
  if (lower.includes("파스타")) return { minCalories: 450, maxCalories: 1100 };
  if (lower.includes("라멘")) return { minCalories: 450, maxCalories: 1100 };
  if (lower.includes("비빔밥")) return { minCalories: 450, maxCalories: 900 };
  if (lower.includes("버거") || lower.includes("햄버거")) return { minCalories: 350, maxCalories: 1100 };
  if (lower.includes("상차림") || lower.includes("식탁")) return { minCalories: 500, maxCalories: 1300 };
  return { minCalories: 250, maxCalories: 1200 };
}

function extractFirstNutritionLikeItem(text) {
  try {
    const json = JSON.parse(text);
    const item = json.body?.items?.[0] || json.items?.[0] || json.data?.[0];
    if (!item) return null;
    return {
      name: item.DESC_KOR || item.foodNm || item.name,
      calories: item.NUTR_CONT1 || item.enerc || item.calories,
      carbs: item.NUTR_CONT2 || item.chocdf || item.carbs,
      protein: item.NUTR_CONT3 || item.prot || item.protein,
      fat: item.NUTR_CONT4 || item.fatce || item.fat
    };
  } catch {
    return null;
  }
}

function status(id, title, message, state) {
  return { id, title, message, state };
}

function normalizeText(value) {
  return typeof value === "string" ? value.trim() : "";
}

function numberFrom(value, fallback) {
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

function isLikelyKoreanFood(foodName) {
  return /[가-힣]/.test(foodName);
}

function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value));
}

async function readJSON(request, maxBytes) {
  const chunks = [];
  let total = 0;
  for await (const chunk of request) {
    total += chunk.length;
    if (total > maxBytes) {
      const error = new Error("Request is too large.");
      error.statusCode = 413;
      error.code = "payload_too_large";
      error.publicMessage = "사진 용량이 너무 큽니다. 다시 촬영하거나 이미지 크기를 줄여주세요.";
      throw error;
    }
    chunks.push(chunk);
  }
  try {
    return JSON.parse(Buffer.concat(chunks).toString("utf8") || "{}");
  } catch {
    const error = new Error("Invalid JSON.");
    error.statusCode = 400;
    error.code = "invalid_json";
    error.publicMessage = "요청 형식이 올바르지 않습니다.";
    throw error;
  }
}

function sendJSON(response, statusCode, payload) {
  response.writeHead(statusCode, {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store"
  });
  response.end(JSON.stringify(payload));
}

function sendError(response, statusCode, code, message) {
  sendJSON(response, statusCode, { error: { code, message } });
}

function validateAuth(request) {
  const token = process.env.LIFE_CHECK_ANALYSIS_TOKEN;
  if (!token) return null;
  const auth = request.headers.authorization || "";
  const headerToken = request.headers["x-lifecheck-token"];
  const bearer = auth.startsWith("Bearer ") ? auth.slice("Bearer ".length) : "";
  return bearer === token || headerToken === token ? null : "분석 서버 인증이 필요합니다.";
}

function validateRateLimit(request) {
  const forwardedFor = request.headers["x-forwarded-for"];
  const key = Array.isArray(forwardedFor)
    ? forwardedFor[0]
    : forwardedFor?.split(",")[0]?.trim() || request.socket.remoteAddress || "unknown";
  const now = Date.now();
  const current = rateLimitBuckets.get(key);
  if (!current || now - current.startedAt > rateLimitWindowMs) {
    rateLimitBuckets.set(key, { startedAt: now, count: 1 });
    return null;
  }
  current.count += 1;
  return current.count > rateLimitMax ? "요청이 너무 많습니다. 잠시 후 다시 시도하세요." : null;
}

function providerReadiness() {
  const openaiVision = Boolean(process.env.OPENAI_API_KEY);
  const customVision = Boolean(process.env.AI_VISION_ENDPOINT && process.env.AI_VISION_API_KEY);
  return {
    vision: openaiVision || customVision,
    openaiVision,
    customVision,
    usda: Boolean(process.env.USDA_FDC_API_KEY),
    googleImages: Boolean(process.env.GOOGLE_CUSTOM_SEARCH_KEY && process.env.GOOGLE_CUSTOM_SEARCH_CX),
    mfds: Boolean(process.env.MFDS_NUTRITION_API_URL && process.env.MFDS_NUTRITION_API_KEY),
    authToken: Boolean(process.env.LIFE_CHECK_ANALYSIS_TOKEN)
  };
}

function loadLocalEnv() {
  const currentDir = dirname(fileURLToPath(import.meta.url));
  const envPath = join(currentDir, ".env.local");
  if (!existsSync(envPath)) {
    return;
  }
  const lines = readFileSync(envPath, "utf8").split(/\r?\n/);
  for (const line of lines) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith("#")) {
      continue;
    }
    const separator = trimmed.indexOf("=");
    if (separator === -1) {
      continue;
    }
    const key = trimmed.slice(0, separator).trim();
    const value = trimmed.slice(separator + 1).trim();
    if (key && process.env[key] === undefined) {
      process.env[key] = value;
    }
  }
}
