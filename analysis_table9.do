* 최종보고서(12/23 수정본) 표 9와 4.1, 4.3의 추가 수치 재현 (Stata 15 이상)
* 자료: sigungu_postpartum_v2.csv. 검산값은 Python으로 계산했다.
clear all
import delimited "sigungu_postpartum_v2.csv", encoding("utf-8") case(preserve) clear

* 1. 민간시설이 들어선 최소 출생 규모 (4.1)
summarize births25 if n_private>0                  // 검산값 111곳, 최소 291
count if births25<291                              // 82
count if births25<291 & n_private>0                // 0
count if births25<291 & public==1                  // 14
count if births25<291 & has_any==0                 // 68
tabstat births25, by(has_any) stat(n p50)          // 중앙값 145, 1406
tabstat births25 if public==1 & n_private==0, stat(n p50)   // 24곳, 244.5

* 2. 가장 가까운 공공시설이 다른 시도에 있는 무시설 시군구 (4.3)
gen pub_sido = ustrregexs(1) if ustrregexm(nearest_pub, "\((.*)\)")
count if has_any==0 & pub_sido!=sido_nm            // 44
tabstat births25 if has_any==0 & pub_sido!=sido_nm, stat(sum)   // 16458

* 3. 자원 부족의 다섯 유형 (표 9)
gen byte far = d_public_km>30
gen type5 = .
replace type5 = 1 if has_any==0 & far==1
replace type5 = 2 if has_any==0 & far==0
replace type5 = 3 if has_any==1 & public==0 & far==1
replace type5 = 4 if has_any==1 & public==0 & far==0
replace type5 = 5 if public==1
label define t5 1 "가" 2 "나" 3 "다" 4 "라" 5 "마"
label values type5 t5
tabstat births25, by(type5) stat(n sum)            // 56/14523, 38/12199, 47/89224, 60/122345, 28/16050
tab type5 group
