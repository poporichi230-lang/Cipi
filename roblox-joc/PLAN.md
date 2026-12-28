# Vault Breakers: planul jocului

**Scop:** cât mai mulți bani. Textul din joc e în engleză, pentru piața mare. Numele e provizoriu.

**Ideea:** spargi comori, le vinzi, iei o unealtă mai bună, deschizi o zonă nouă. În piață stă un seif uriaș pe care îl sparge tot serverul împreună; cine a ajutat e plătit.

**De ce asta (radar, 28 dec 2026):** la „spargi/sapi”, jocurile noi cresc de 1,6 ori, cu încredere mare, iar tema „bani” e la +38% în 7 zile. Seiful comun ne deosebește de celelalte.

## Ce e construit: doar bucla de bază

| Parte | Cum merge |
|---|---|
| Spart | apeși oriunde (sau ții apăsat pe calculator) și lovești cea mai apropiată comoară |
| Vândut | stai pe un pătrat verde SELL |
| Unelte | 6, de la ciocan ruginit la laser; fiecare lovește mai tare și cară mai mult |
| Zone | 3: Back Alley, City Bank ($600), Gold Casino ($9.000) |
| Seif uriaș | 40 de lovituri de unul singur, plus 25 pentru fiecare jucător în plus; revine în 90 s |

Ritm calculat, nu măsurat pe oameni: prima unealtă la 30 s, City Bank la circa 5 min, Gold Casino la circa 12 min, ultima unealtă la circa 23 min.

**Lipsesc intenționat:** salvarea progresului, magazinul cu Robux, sunetele, arta. Când ieși din joc, o iei de la zero.

## Testul de 5 minute

1. Deschide `VaultBreakers.rbxl` cu dublu-clic. Vezi doar o podea; harta apare la Play.
2. Apasă **Play** (sau F5). Mergi cu W A S D, lovești cu clic.
3. Urmează textul galben de sus: spargi, vinzi pe verde, cumperi la magazinul albastru cu tasta E.
4. Întoarce-te spre seiful uriaș din spatele tău și sparge-l.
5. Notează două lucruri: unde te-ai plictisit și unde n-ai știut ce să faci.

## Ordinea de aici încolo

| Pas | Gata când |
|---|---|
| 1. Verificare în Studio și testul de 5 minute | zero erori și vrei să mai joci |
| 2. Salvarea progresului | ieși, intri, ai aceiași bani |
| 3. Aspect: telefon, efecte, sunet, artă | arată bine pe un ecran de telefon |
| 4. Bani: pass-uri (bani dubli, sac mare, lovit automat) și produse | o cumpărare de test trece și nu se dublează |
| 5. Iconiță, imagini, text, publicare | „da” de la Ciprian |
| 6. Ceva nou în fiecare săptămână | se vede câți revin a doua zi și după 7 zile |

„Da” obligatoriu înainte de bani, Robux, publicare și reclame.

## Unde e fiecare lucru

- Cifrele jocului (prețuri, putere, premii): `src/shared/Config.luau`
- Regulile: `src/server` · Ecranul: `src/client` · Testele: `tests/run.luau`
- Refaci jocul din cod: `rojo build -o VaultBreakers.rbxl`, apoi testele: `lune run tests/run`
