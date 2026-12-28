* 공공산후조리원 접근성 분석 재현용 do-file v2 (Stata 15 이상)
* 자료: sigungu_postpartum_v2.csv (시군구 229개 단위, 2018 경계, 일반구는 시로 통합)
* 주요 변수
*   n_all 산후조리원 수, public 공공 소재(1), n_private 민간 수, has_any 시설 있음(1)
*   seoul_type 서울형 안심 산후조리원 지정 자치구(1), supply_type 공급 유형
*   group 지역유형(1 서울 자치구 ~ 5 도 지역 군)
*   d_any_km / d_public_km 최근접 시설 / 공공시설 소재 시군구까지 직선거리(km, EPSG:5179 대표점)
*   births25 2025년 출생아 수(KOSIS 인구동향조사)
*   ctr_per1k 출생아 1천 명당 관내 시설 수
*   A_2sfca30 2SFCA 근사 지수(직선 30km 집수역, 시설 수를 공급량으로 사용, 출생아 1천 명당)
*   rooms_pub 공공시설 객실 수(공개된 12곳), cap_year 객실x26, cap_ratio_local 수용능력/관내 출생아
*   nearest_pub 최근접 공공시설 소재 시군구, catch_births 집수역 출생아, cap_ratio_catch 수용능력/집수역 출생아

clear all
import delimited "sigungu_postpartum_v2.csv", encoding("utf-8") case(preserve) clear

* 1. 지역유형별 기술통계 (표 3, 표 4)
tabstat n_all has_any public births25 d_any_km d_public_km ctr_per1k A_2sfca30, by(group) stat(n sum mean p50 max) format(%9.2f)
tab supply_type
* 무시설 시군구 출생아 비율 (표 4)
gen births_nocenter = births25*(has_any==0)
tabstat births25 births_nocenter, by(group) stat(sum)

* 2. 시설 부재 비율 차이: 카이제곱 (5개 유형)
tab group has_any, row chi2

* 3. 서울 자치구 대 도 지역 군
preserve
keep if inlist(group, "1 서울 자치구", "5 도 지역 군")
tab group has_any, exact
ranksum d_any_km, by(group)
ranksum d_public_km, by(group)
ranksum ctr_per1k, by(group)
ranksum A_2sfca30, by(group)
restore

* 4. 서울 자치구 대 도 지역 시 (공공 거리)
preserve
keep if inlist(group, "1 서울 자치구", "4 도 지역 시")
ranksum d_public_km, by(group)
restore

* 5. 5개 유형 전체: Kruskal-Wallis
kwallis d_any_km, by(group)
kwallis d_public_km, by(group)
kwallis ctr_per1k, by(group)
kwallis A_2sfca30, by(group)

* 6. 공공시설 소재지 중 민간 대체재 없는 곳, 군 지역 시설 성격
count if public==1
count if public==1 & n_private==0
list sido_nm uname if public==1 & n_private==0, sep(0)
list sido_nm uname n_all public if group=="5 도 지역 군" & n_all>0, sep(0)

* 7. 공공시설 수용능력 (표 5)
list sido_nm uname rooms_pub cap_year births25 cap_ratio_local catch_births cap_ratio_catch if !missing(rooms_pub), sep(0)

* 참고: ranksum은 동순위 보정 z를, kwallis는 동순위 보정 chi2를 함께 보고한다.
* 보고서의 z 부호는 by(group)에서 서울 자치구가 첫 집단일 때 기준이다.
