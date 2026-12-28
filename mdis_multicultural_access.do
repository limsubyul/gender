* MDIS 출생 연간자료(B형) 다문화 출생과 산후조리원 접근성 결합 분석 (Stata 15 이상)
* 원자료: 2022~2025년 csv 4개(971,872건), 접근성 자료: sigungu_postpartum_v2.csv(229개 시군구)
* 괄호 안 "검산값"은 같은 절차를 Python으로 계산한 값이다. Stata 결과와 대조할 것.

clear all
set more off

* 0. 경로 (폴더를 옮겼으면 이 두 줄만 수정)
global mdis "/Users/limsubyul/Downloads/출생_연간자료_B형_20261223_60171_데이터"
global proj "/Users/limsubyul/Desktop/젠더와 도시계획 개인프로젝트 /최종"

* 1. 4개년 자료 불러와 합치기
*    첫 줄(한글 변수명)은 건너뛰므로 인코딩(CP949) 문제가 생기지 않는다. 코드의 앞자리 0을 지키려고 모두 문자로 읽는다.
tempfile births
local first = 1
foreach y of numlist 2022/2025 {
    import delimited "$mdis/`y'_출생_연간자료_B형_20261223_60171.csv", ///
        delimiter(",") varnames(nonames) rowrange(2) stringcols(_all) clear
    rename (v1 v2 v3 v4 v5 v6 v7 v8) (yr_s byr_s sido_c sgg_c f_nat m_nat m_cty f_cty)
    if `first' == 0 append using `births'
    save `births', replace
    local first = 0
}
destring yr_s, gen(yr)
tab yr                                   // 검산값 249,186 / 230,028 / 238,317 / 254,341

* 2. 다문화 출생 정의: 부모 중 한 명 이상이 귀화한국인(2) 또는 외국인(3). 미상(9)만 있는 경우는 0
tab f_nat m_nat
gen byte mc     = inlist(f_nat,"2","3") | inlist(m_nat,"2","3")
gen byte mc_mom = inlist(m_nat,"2","3")          // 어머니가 외국인 또는 귀화자
gen byte mtype  = cond(mc_mom==1, 2, cond(mc==1, 1, 0))
label define mt 0 "비다문화" 1 "아버지만 외국인, 귀화자" 2 "어머니가 외국인, 귀화자"
label values mtype mt
tab yr mc                                // 검산값 12,526 / 12,150 / 13,416 / 13,347
quietly count if mc==1 & yr==2025
assert r(N) == 13347                     // 국가데이터처 공식 발표값

* 3. 시군구 코드를 기존 자료(2018년 경계, 일반구는 시로 통합)에 맞추기
gen str5 code  = sido_c + sgg_c
gen str5 ucode = code
gen sggn = real(sgg_c)
replace ucode = sido_c + string(sggn-200, "%03.0f") if sggn>=500   // 군 코드가 2023년부터 5xx로 바뀜
replace ucode = "37310" if code=="22520"                            // 군위군(2023.7 대구 편입)은 경북으로
replace ucode = "23030" if code=="23090"                            // 인천 미추홀구(옛 남구)
replace ucode = substr(ucode,1,4)+"0" if substr(ucode,5,1)!="0"     // 수원 장안구 등 일반구는 시로

* 4. 시군구 접근성 자료 붙이기
preserve
import delimited "$proj/sigungu_postpartum_v2.csv", encoding("utf-8") case(preserve) stringcols(1) clear
keep ucode uname sido_nm group has_any public n_all d_any_km d_public_km A_2sfca30 births25
tempfile acc
save `acc'
restore

gen byte one = 1
collapse (sum) n=one, by(ucode yr mc mtype)       // 97만 건을 빈도로 접어 계산 속도를 높임
merge m:1 ucode using `acc', assert(match) nogenerate
encode ucode, gen(uid)
gen byte grp       = real(substr(group,1,1))      // 1 서울 2 인천경기 3 광역시 4 도 지역 시 5 도 지역 군
gen byte no_center = has_any==0
gen byte any20     = d_any_km>20
gen byte pub30     = d_public_km>30
gen lnb            = ln(births25)

* 결합 검증: 2025년 시군구별 합계가 기존 KOSIS 출생아 수와 같은지
bysort ucode: egen chk = total(n*(yr==2025))
assert chk == births25

* 5. [분석 1] 노출 비교: 다문화 출생과 비다문화 출생이 놓인 접근성
tab mc no_center [fw=n], row nofreq      // 검산값 시설 없는 시군구: 비다문화 10.3%, 다문화 14.7%
tab mc any20     [fw=n], row nofreq      // 검산값 4.1%, 7.1%
tab mc pub30     [fw=n], row nofreq      // 검산값 40.8%, 41.2%
tabstat d_any_km d_public_km [fw=n], by(mc) stat(mean p50) format(%9.2f)
tab grp mc [fw=n], row nofreq            // 검산값 다문화 비중 5.23 5.38 4.24 5.31 9.13
tab mtype no_center [fw=n], row nofreq   // 검산값 10.3, 8.9, 16.3

* 6. [분석 2] 위험비를 단계별로: 포아송 회귀, 시군구 군집표준오차
*    접근성은 시군구마다 하나의 값이므로 vce(cluster uid)가 반드시 필요하다.
poisson no_center i.mc i.yr              [fw=n], irr vce(cluster uid)   // 검산값 1.42 [1.27, 1.59]
estimates store m1
poisson no_center i.mc i.yr i.grp if grp>1 [fw=n], irr vce(cluster uid)   // 검산값 1.16 [1.08, 1.24]
estimates store m2
poisson no_center i.mc i.yr i.grp c.lnb if grp>1 [fw=n], irr vce(cluster uid)   // 검산값 1.03 [0.97, 1.10]
estimates store m3
estimates table m1 m2 m3, keep(1.mc) eform b(%6.3f) p(%6.3f)
* 서울은 시설 없는 자치구가 0곳이어서 i.grp를 넣으면 계수가 수렴하지 않을 수 있다. 그래서 m2, m3에서는 서울을 뺐고, 넣고 계산한 mc 값과 같다.

poisson pub30 i.mc i.yr                  [fw=n], irr vce(cluster uid)   // 검산값 1.01 [0.95, 1.08]
poisson pub30 i.mc i.yr i.grp            [fw=n], irr vce(cluster uid)   // 검산값 1.02 [0.96, 1.08]

* 7. [분석 3] 격차 분해(Kitagawa): 어느 지역유형에 사는가(구성) 대 같은 유형 안의 차이
preserve
gen n_mc  = n*mc
gen n_nm  = n*(mc==0)
gen nc_mc = n_mc*no_center
gen nc_nm = n_nm*no_center
collapse (sum) n_mc n_nm nc_mc nc_nm, by(grp)
egen T1 = total(n_mc)
egen T0 = total(n_nm)
gen p1 = n_mc/T1
gen p0 = n_nm/T0
gen r1 = nc_mc/n_mc
gen r0 = nc_nm/n_nm
gen comp   = 100*(p1-p0)*(r1+r0)/2
gen within = 100*(r1-r0)*(p1+p0)/2
list grp p1 p0 r1 r0 comp within, sep(0)
tabstat comp within, stat(sum)           // 검산값 구성 2.40%p, 유형 내 1.95%p (합 4.35%p)
restore

* 8. [분석 4] 시군구 단위: 다문화 비중과 시설 유무, 중첩 취약 시군구
gen n_mcall = n*mc
collapse (sum) births=n mc_n=n_mcall (first) uname sido_nm group grp no_center public pub30 ///
    d_any_km d_public_km, by(ucode)
gen mc_share = 100*mc_n/births
gen lnb4 = ln(births)
ranksum mc_share, by(no_center)
tabstat mc_share, by(no_center) stat(n p50)          // 검산값 중앙값 5.05, 8.30
poisson mc_n i.no_center i.grp,          exposure(births) irr vce(robust)   // 검산값 1.28 [1.15, 1.42]
poisson mc_n i.no_center i.grp c.lnb4,   exposure(births) irr vce(robust)   // 검산값 1.05 [0.94, 1.17]
_pctile mc_share, p(75)
gen byte mc_top25 = mc_share>=r(r1)
gen byte triple = no_center==1 & pub30==1 & mc_top25==1
count if triple==1                                    // 검산값 27
gsort -mc_n
list sido_nm uname births mc_n mc_share d_any_km d_public_km if triple==1, sep(0)

* 9. [견고성] 2025년만: 위 4번까지 실행한 뒤 keep if yr==2025 를 넣고 6번을 다시 돌린다.
*    검산값: 지역유형 통제 전 1.44 [1.29, 1.62], 통제 후 1.18 [1.09, 1.28]
export delimited using "$proj/sigungu_multicultural_result.csv", replace
