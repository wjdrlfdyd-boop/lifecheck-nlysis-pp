const baseURL = process.argv[2];
const token = process.argv[3] || process.env.LIFE_CHECK_ANALYSIS_TOKEN || "";

if (!baseURL) {
  console.error("Usage: node scripts/check-production.mjs https://your-server.example [token]");
  process.exit(1);
}

const origin = baseURL.replace(/\/+$/, "");

const health = await fetch(`${origin}/health`, {
  headers: token ? { authorization: `Bearer ${token}` } : {}
});
const healthBody = await health.json();
console.log("Health:");
console.log(JSON.stringify(healthBody, null, 2));

const analysis = await fetch(`${origin}/analyze-meal`, {
  method: "POST",
  headers: {
    "content-type": "application/json",
    ...(token ? { authorization: `Bearer ${token}` } : {})
  },
  body: JSON.stringify({
    imageBase64: "",
    hint: "한식 상차림 밥 국 김치 삼겹살 콜라",
    locale: "ko-KR",
    mealType: "점심",
    clientVersion: "LifeCheck-production-check"
  })
});

const analysisBody = await analysis.json();
console.log("\nAnalyze meal:");
console.log(JSON.stringify({
  status: analysis.status,
  selectedCandidateID: analysisBody.selectedCandidateID,
  candidates: analysisBody.candidates?.map((candidate) => ({
    title: candidate.title,
    subtitle: candidate.subtitle,
    kcal: candidate.nutrition?.calories
  })),
  sourceStatuses: analysisBody.sourceStatuses
}, null, 2));
