/// Verzia onboardingu. Zvýš pri väčšom update, ak chceš existujúcim používateľom
/// ukázať „Čo je nové" obrazovku ([OnboardingUpdateScreen]).
///   0            → nový používateľ → plný [OnboardingScreen]
///   1..CURRENT-1 → existujúci po update → [OnboardingUpdateScreen]
///   >= CURRENT   → rovno do appky
///
/// 9 = v11.3.1 (sépia, Biblia offline audio + poznámka k veršu, zdieľanie
///     s fotkou, záložka na celej obrazovke, príprava na spoveď)
/// 8 = v11.3 (Vianoce 2026: Biblia v SK, Potulky ukážka, voľba hlasu lectia,
///     oprava audia po dohraní)
const int kCurrentOnboardingVersion = 9;
