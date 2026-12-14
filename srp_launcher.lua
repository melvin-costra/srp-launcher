script_author("Melvin Costra & drankwater")
script_name("SRP Launcher")
script_description("Позволяет подключатся к серверам Samp-Rp с SA-MP клиента будто вы играете на лаунчере (лутаете по 40 SRP COINS в час). Применяет лаунчерным авто их хендлинг (моделька остается стандартной но физика авто становится лаунчерной)")
script_version("v1.0.0")
script_url("https://github.com/melvin-costra/srp-launcher.git")

local ffi = require 'ffi'
local bit = require 'bit'
local sampev = require 'samp.events'
local memory = require 'memory'

-- ============================================================================
-- Launcher vehicle table
-- ============================================================================

local vehicles = {
    [13891]={model=579,code="escalade",name="Cadillac Escalade 2016",type="car",mass=2000,turnMass=4000,drag=2.2,com={0,0,-0.6},submerged=80,traction={0.75,0.85,0.5},transmission={5,170,36,12,"full","petrol"},brake={8,0.5,false},steering=30,suspension={0.8,0.08,0,0.35,-0.31,0.5,0},seat=0.38,damage=0.35,cost=40000,modelFlags=0,handlingFlags=3246080,lights={0,1},animation=22},
    [13892]={model=402,code="audirs5",name="Audi RS5",type="car",mass=1500,turnMass=4000,drag=2,com={0,0,-0.1},submerged=85,traction={0.7,0.9,0.5},transmission={5,250,41,5,"rear","petrol"},brake={11,0.45,false},steering=30,suspension={0.68,0.12,0,0.28,-0.24,0.55,0.4},seat=0.25,damage=0.5,cost=35000,modelFlags=10240,handlingFlags=270532608,lights={1,1},animation=0},
    [13893]={model=405,code="bmwm5",name="BMW M5",type="car",mass=1500,turnMass=3000,drag=2,com={0,0.1,-0.1},submerged=85,traction={0.81,0.8,0.5},transmission={5,250,47,40,"rear","petrol"},brake={11,0.45,false},steering=35,suspension={1.2,0.15,0,0.28,-0.2,0.5,0.3},seat=0.25,damage=0.5,cost=35000,modelFlags=1073752068,handlingFlags=67108864,lights={1,1},animation=0},
    [13894]={model=445,code="cadillacctsv",name="Cadillac CTS-V",type="car",mass=1200,turnMass=3000,drag=2,com={0,-0.2,-0.2},submerged=70,traction={0.85,0.9,0.5},transmission={5,270,38,10,"rear","petrol"},brake={11.1,0.48,false},steering=35,suspension={0.8,0.2,0,0.1,-0.15,0.5,0.6},seat=0.4,damage=0.54,cost=105000,modelFlags=3221233668,handlingFlags=2129920,lights={0,0},animation=1},
    [13895]={model=579,code="ford150",name="Ford F-150",type="car",mass=3500,turnMass=11156.2,drag=2.2,com={0,0,-0.2},submerged=80,traction={0.8,0.8,0.52},transmission={5,170,32,5,"full","petrol"},brake={8.5,0.5,false},steering=30,suspension={0.7,0.15,0,0.34,-0.2,0.5,0.5},seat=0.44,damage=0.3,cost=40000,modelFlags=16416,handlingFlags=5242880,lights={0,1},animation=0},
    [13896]={model=560,code="merse63",name="Mercedes-Benz E63 AMG (W212)",type="car",mass=1200,turnMass=2500,drag=1.8,com={0,-0.15,-0.2},submerged=70,traction={0.75,0.9,0.48},transmission={5,250,42,10,"rear","petrol"},brake={8,0.58,false},steering=30,suspension={1,0.13,5,0.4,-0.1,0.45,0.3},seat=0.15,damage=0.54,cost=105000,modelFlags=3221233668,handlingFlags=2113536,lights={0,0},animation=1},
    [13897]={model=506,code="stinger86",name="Stinger VCS",type="car",mass=1200,turnMass=3000,drag=2,com={0,-0.2,-0.2},submerged=70,traction={0.8,0.9,0.5},transmission={5,230,30,10,"rear","petrol"},brake={11.1,0.48,false},steering=35,suspension={0.8,0.2,0,0.1,-0.15,0.5,0.6},seat=0.4,damage=0.54,cost=105000,modelFlags=3221366788,handlingFlags=2129920,lights={0,0},animation=19},
    [13898]={model=411,code="infernus86",name="Infernus VCS",type="car",mass=1400,turnMass=2725.3,drag=1.5,com={0,0,-0.25},submerged=70,traction={0.7,0.8,0.5},transmission={5,240,32,10,"full","petrol"},brake={11,0.51,false},steering=30,suspension={1.2,0.19,0,0.25,-0.1,0.5,0.4},seat=0.37,damage=0.72,cost=95000,modelFlags=1073750020,handlingFlags=12599296,lights={1,1},animation=1},
    [13899]={model=429,code="banshee86",name="Banshee VCS",type="car",mass=1410,turnMass=3200,drag=2,com={0,0,-0.2},submerged=70,traction={0.75,0.89,0.5},transmission={5,195,34,10,"rear","petrol"},brake={8,0.52,false},steering=34,suspension={1.6,0.1,5,0.3,-0.05,0.5,0.3},seat=0.15,damage=0.49,cost=44800,modelFlags=8196,handlingFlags=2097152,lights={1,1},animation=1},
    [13900]={model=451,code="deluxo86",name="Deluxo VCS",type="car",mass=1400,turnMass=2725.3,drag=2,com={0,0,-0.25},submerged=70,traction={0.8,0.85,0.52},transmission={5,200,30.5,10,"full","petrol"},brake={10,0.53,false},steering=30,suspension={1.2,0.19,0,0.27,-0.16,0.5,0.35},seat=0.37,damage=0.52,cost=45000,modelFlags=1073750020,handlingFlags=12599298,lights={1,1},animation=1},
    [13901]={model=470,code="patriotclas",name="Patriot VCS",type="car",mass=2700,turnMass=8668.7,drag=2.5,com={0,0,-0.4},submerged=80,traction={0.7,0.85,0.5},transmission={5,167,26.5,20,"full","diesel"},brake={8,0.5,false},steering=30,suspension={1.5,0.08,4,0.35,-0.35,0.5,0},seat=0.28,damage=0.25,cost=50000,modelFlags=2105416,handlingFlags=3163140,lights={0,1},animation=0},
    [13902]={model=470,code="patrioth1",name="Patriot LCS",type="car",mass=3000,turnMass=9168.7,drag=2.5,com={0,0,-0.7},submerged=80,traction={0.7,0.85,0.5},transmission={5,165,28.5,25,"full","diesel"},brake={8,0.5,false},steering=30,suspension={1.5,0.08,4,0.35,-0.35,0.5,0},seat=0.28,damage=0.25,cost=51000,modelFlags=2105416,handlingFlags=3145732,lights={0,1},animation=0},
    [13903]={model=579,code="infinitiqx70",name="Infiniti QX70",type="car",mass=1400,turnMass=3400,drag=2.4,com={0,0.1,-0.1},submerged=75,traction={0.8,0.8,0.5},transmission={5,250,45,5,"full","petrol"},brake={10,0.5,false},steering=30,suspension={1,0.15,0,0.28,-0.2,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=10240,handlingFlags=67108866,lights={1,1},animation=0},
    [13904]={model=507,code="kiastinger",name="Kia Stinger",type="car",mass=1850,turnMass=2900,drag=2,com={0,0,-0.2},submerged=75,traction={0.65,0.95,0.5},transmission={5,270,42,15,"full","petrol"},brake={10.3,0.5,false},steering=35,suspension={1,0.1,0,0.3,-0.11,0.5,0.3},seat=0.2,damage=0.56,cost=35000,modelFlags=8192,handlingFlags=4194304,lights={0,1},animation=0},
    [13905]={model=579,code="bmwx6",name="BMW X6M",type="car",mass=2000,turnMass=4000,drag=2.5,com={0,0,-0.35},submerged=80,traction={0.75,0.85,0.54},transmission={5,270,48,10,"full","petrol"},brake={8,0.5,false},steering=35,suspension={0.9,0.08,0,0.45,-0.25,0.5,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=16416,handlingFlags=1048580,lights={0,1},animation=0},
    [13906]={model=579,code="suburbciv",name="Chevrolet Suburban (Civil)",type="car",mass=3500,turnMass=11156.2,drag=2.2,com={0,0,-0.2},submerged=80,traction={0.8,0.8,0.52},transmission={5,220,37,20,"full","petrol"},brake={8.5,0.5,false},steering=30,suspension={0.7,0.15,0,0.34,-0.2,0.5,0.5},seat=0.44,damage=0.3,cost=40000,modelFlags=16416,handlingFlags=5242880,lights={0,1},animation=0},
    [13907]={model=477,code="phobosvt",name="Phobos VT '98",type="car",mass=1700,turnMass=4500,drag=2.2,com={0,0,-0.2},submerged=85,traction={0.8,0.8,0.52},transmission={5,200,26,5,"rear","petrol"},brake={6,0.55,false},steering=30,suspension={0.9,0.1,0,0.15,-0.05,0.5,0.4},seat=0.25,damage=0.5,cost=55000,modelFlags=4464644,handlingFlags=16386,lights={1,1},animation=0},
    [13908]={model=419,code="idaho86",name="Idaho '86",type="car",mass=1600,turnMass=4000,drag=2.5,com={0,0,0.25},submerged=75,traction={0.75,0.7,0.52},transmission={5,160,16,5,"rear","petrol"},brake={6.2,0.55,false},steering=30,suspension={1,0.1,0.28,0.35,-0.17,0.5,0.5},seat=0.22,damage=0.54,cost=19000,modelFlags=0,handlingFlags=268435457,lights={0,3},animation=0},
    [13909]={model=426,code="polaris",name="Polaris V8",type="car",mass=1800,turnMass=4700,drag=2.2,com={0,0,-0.2},submerged=75,traction={0.66,0.75,0.5},transmission={5,200,27,11,"rear","petrol"},brake={10,0.5,false},steering=35,suspension={0.8,0.05,0,0.3,-0.25,0.5,0.3},seat=0.2,damage=0.5,cost=44000,modelFlags=8192,handlingFlags=262146,lights={0,1},animation=0},
    [13910]={model=480,code="deimossp",name="Deimos SP",type="car",mass=1700,turnMass=2725.3,drag=1.5,com={0,0,-0.25},submerged=70,traction={0.7,0.8,0.5},transmission={5,240,23,10,"rear","petrol"},brake={8,0.51,true},steering=30,suspension={1.2,0.19,0,0.25,-0.1,0.5,0.4},seat=0.37,damage=0.72,cost=98000,modelFlags=1073750020,handlingFlags=4243456,lights={1,1},animation=1},
    [13911]={model=550,code="exsess",name="Forelli ExSess",type="car",mass=2200,turnMass=4000,drag=2.1,com={0,0,-0.3},submerged=70,traction={0.8,0.75,0.5},transmission={4,160,24,10,"rear","petrol"},brake={8.17,0.52,false},steering=35,suspension={1.2,0.2,0,0.3,-0.2,0.5,0},seat=0.3,damage=0.64,cost=19000,modelFlags=8192,handlingFlags=0,lights={1,1},animation=0},
    [13912]={model=458,code="argento",name="Sindacco Argento",type="car",mass=1800,turnMass=4900,drag=2,com={0,0.2,-0.1},submerged=75,traction={0.68,0.8,0.52},transmission={5,195,24,5,"rear","petrol"},brake={5,0.5,false},steering=35,suspension={1.2,0.2,0,0.2,-0.15,0.5,0.3},seat=0.24,damage=0.4,cost=25000,modelFlags=8224,handlingFlags=2,lights={1,1},animation=0},
    [13913]={model=410,code="manana98",name="Manana LCS",type="car",mass=1400,turnMass=2998.3,drag=2,com={0,0.1,-0.3},submerged=75,traction={0.8,0.85,0.47},transmission={5,200,15,5,"rear","petrol"},brake={8,0.45,false},steering=30,suspension={1.3,0.15,0,0.28,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=3221235712,handlingFlags=67108865,lights={1,1},animation=0},
    [13914]={model=547,code="stanier86",name="Stanier VCS",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.52},transmission={5,200,23,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={0.9,0.08,0,0.28,-0.17,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073741824,handlingFlags=270532616,lights={0,1},animation=0},
    [13915]={model=529,code="echo",name="Stanier LCS",type="car",mass=1400,turnMass=3721.3,drag=1.8,com={0,-0.4,0},submerged=75,traction={0.75,0.85,0.52},transmission={5,200,28,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1.3,0.12,0,0.28,-0.12,0.38,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073741824,handlingFlags=270532616,lights={0,1},animation=0},
    [13916]={model=602,code="v8ghost",name="V8 Ghost",type="car",mass=1500,turnMass=3000,drag=1.8,com={0,0,-0.2},submerged=70,traction={0.75,0.9,0.48},transmission={5,200,31,10,"rear","petrol"},brake={8,0.58,false},steering=35,suspension={1,0.13,5,0.25,-0.1,0.45,0.3},seat=0.15,damage=0.54,cost=95000,modelFlags=3221233668,handlingFlags=4243458,lights={0,0},animation=1},
    [13917]={model=424,code="bfinject86",name="BF Injection LCS",type="car",mass=1200,turnMass=2000,drag=4,com={0,-0.1,-0.1},submerged=80,traction={0.75,0.85,0.5},transmission={4,170,35,10,"rear","petrol"},brake={6,0.5,false},steering=35,suspension={1,0.07,5,0.2,-0.15,0.45,0},seat=0.38,damage=0.4,cost=15000,modelFlags=2103556,handlingFlags=3179008,lights={1,2},animation=25},
    [13918]={model=542,code="hellenbach",name="Hellenbach GT",type="car",mass=1800,turnMass=3200,drag=2,com={0,0,-0.2},submerged=70,traction={0.65,0.8,0.5},transmission={4,200,25,10,"rear","petrol"},brake={8,0.52,false},steering=37,suspension={1.2,0.1,4,0.3,-0.15,0.5,0.3},seat=0.15,damage=0.3,cost=35000,modelFlags=2367488,handlingFlags=2,lights={2,2},animation=1},
    [13919]={model=415,code="cheetah98",name="Cheetah LCS",type="car",mass=1150,turnMass=2500,drag=2,com={0,-0.2,-0.2},submerged=70,traction={0.79,0.9,0.5},transmission={5,230,34.5,10,"rear","petrol"},brake={10.1,0.48,true},steering=35,suspension={0.8,0.2,0,0.1,-0.15,0.5,0.6},seat=0.4,damage=0.54,cost=115000,modelFlags=3221233668,handlingFlags=2129920,lights={0,0},animation=1},
    [13920]={model=411,code="infernus98",name="Infernus LCS",type="car",mass=1400,turnMass=2725.3,drag=1.5,com={0,0,-0.25},submerged=70,traction={0.7,0.8,0.5},transmission={5,240,31,10,"full","petrol"},brake={11,0.51,true},steering=30,suspension={1.2,0.19,0,0.25,-0.1,0.5,0.4},seat=0.37,damage=0.72,cost=95000,modelFlags=1073750020,handlingFlags=12599296,lights={1,1},animation=1},
    [13921]={model=400,code="landstal98",name="Landstalker LCS",type="car",mass=2400,turnMass=5500,drag=2.5,com={0,0,-0.3},submerged=70,traction={0.62,0.89,0.5},transmission={5,160,27,25,"full","diesel"},brake={7,0.45,false},steering=35,suspension={0.9,0.053,0,0.4,-0.2,0.5,0.3},seat=0.44,damage=0.3,cost=37000,modelFlags=32,handlingFlags=17412,lights={0,1},animation=0},
    [13922]={model=545,code="thunder",name="Thunder-Rodd",type="car",mass=2000,turnMass=4500,drag=2.5,com={0,0,-0.1},submerged=75,traction={0.75,0.75,0.52},transmission={5,165,24,10,"rear","petrol"},brake={8.1,0.5,false},steering=30,suspension={0.45,0.1,0,0.02,-0.25,0.5,0.5},seat=0.18,damage=0.45,cost=25000,modelFlags=8192,handlingFlags=8421378,lights={2,1},animation=0},
    [13923]={model=422,code="bobcat98",name="Bobcat LCS",type="car",mass=1600,turnMass=3800,drag=2.5,com={0,0,-0.2},submerged=75,traction={0.65,0.85,0.57},transmission={5,169,26,14,"full","diesel"},brake={8.5,0.5,true},steering=35,suspension={1.5,0.1,5,0.35,-0.18,0.4,0},seat=0.26,damage=0.2,cost=30000,modelFlags=64,handlingFlags=1064964,lights={0,1},animation=0},
    [13924]={model=470,code="columb1",name="Cartel Cruiser",type="car",mass=2500,turnMass=7968.7,drag=2.5,com={0,0,-0.3},submerged=80,traction={0.7,0.85,0.5},transmission={5,170,25,20,"full","petrol"},brake={8,0.5,false},steering=30,suspension={1,0.09,0,0.5,-0.25,0.5,0},seat=0.28,damage=0.25,cost=40000,modelFlags=2228288,handlingFlags=7340032,lights={0,1},animation=0},
    [13925]={model=540,code="kuruma98",name="Kuruma LCS",type="car",mass=1500,turnMass=2500,drag=2.2,com={0,0,0},submerged=70,traction={0.7,0.8,0.54},transmission={5,185,25,5,"rear","petrol"},brake={5.5,0.5,false},steering=33,suspension={1.1,0.14,0,0.32,-0.15,0.5,0},seat=0.26,damage=0.55,cost=22000,modelFlags=0,handlingFlags=0,lights={0,3},animation=0},
    [13926]={model=409,code="stretchxs",name="Stretch IV",type="car",mass=2500,turnMass=14000,drag=1.8,com={0,0,0},submerged=75,traction={0.6,0.8,0.5},transmission={5,301,20,25,"rear","petrol"},brake={4,0.4,false},steering=30,suspension={0.8,0.07,0,0.3,-0.23,0.5,0},seat=0.2,damage=0.72,cost=40000,modelFlags=0,handlingFlags=272647169,lights={3,3},animation=0},
    [13927]={model=418,code="blista",name="Blista",type="car",mass=1900,turnMass=2141.7,drag=2.1,com={0,0,0.2},submerged=70,traction={0.8,0.75,0.54},transmission={5,170,20,5,"front","petrol"},brake={7,0.65,false},steering=30,suspension={1.4,0.1,0,0.35,-0.15,0.55,0},seat=0.25,damage=0.5,cost=35000,modelFlags=3221225472,handlingFlags=12582912,lights={1,1},animation=0},
    [13928]={model=558,code="bmwe30",name="BMW E30",type="car",mass=1500,turnMass=3500,drag=2.2,com={0,0.3,-0.15},submerged=75,traction={0.65,0.9,0.5},transmission={5,200,40,5,"rear","petrol"},brake={8,0.5,false},steering=35,suspension={1,0.2,0,0.28,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=1073743872,handlingFlags=67108865,lights={1,1},animation=1},
    [13929]={model=402,code="camaro",name="Chevrolet Camaro SS 2006",type="car",mass=1600,turnMass=4000,drag=2.2,com={0,0.3,-0.15},submerged=85,traction={0.7,0.9,0.45},transmission={5,270,50,5,"rear","petrol"},brake={6,0.55,false},steering=30,suspension={0.8,0.08,0,0.28,-0.24,0.59,0.4},seat=0.25,damage=0.5,cost=110000,modelFlags=10240,handlingFlags=2097152,lights={1,1},animation=0},
    [13930]={model=405,code="bmwm3",name="BMW M3",type="car",mass=1400,turnMass=2200,drag=2.2,com={0,0.1,-0.2},submerged=75,traction={0.7,0.9,0.5},transmission={5,200,40,10,"full","petrol"},brake={11,0.45,false},steering=30,suspension={1.4,0.14,3,0.28,-0.15,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=1073743872,handlingFlags=0,lights={1,1},animation=19},
    [13931]={model=541,code="alfaromeo",name="Alfa Romeo",type="car",mass=1200,turnMass=2500,drag=1.8,com={0,-0.15,-0.2},submerged=70,traction={0.75,0.9,0.48},transmission={5,220,42,10,"rear","petrol"},brake={8,0.58,false},steering=30,suspension={1,0.13,5,0.25,-0.1,0.45,0.3},seat=0.15,damage=0.54,cost=160000,modelFlags=3221233668,handlingFlags=2113536,lights={0,0},animation=1},
    [13932]={model=579,code="raptor",name="Ford Raptor",type="car",mass=3000,turnMass=6000,drag=3,com={0,0.35,0},submerged=80,traction={0.6,0.8,0.4},transmission={5,270,40,15,"full","petrol"},brake={8.5,0.3,false},steering=30,suspension={1,0.12,0,0.24,-0.2,0.5,0.5},seat=0.44,damage=0.3,cost=40000,modelFlags=538968096,handlingFlags=5260288,lights={0,1},animation=0},
    [13933]={model=516,code="mark2",name="Toyota Mark II",type="car",mass=1800,turnMass=4500,drag=2.1,com={0,0.1,-0.1},submerged=75,traction={0.6,0.85,0.5},transmission={5,200,35,10,"rear","petrol"},brake={7,0.5,false},steering=30,suspension={1,0.15,0,0.28,-0.16,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=10240,handlingFlags=67108864,lights={1,1},animation=0},
    [13934]={model=579,code="gelik",name="Mercedes-Benz G65 AMG",type="car",mass=3500,turnMass=11156.2,drag=2.2,com={0,0,-0.2},submerged=80,traction={0.8,0.8,0.52},transmission={5,270,40,25,"full","petrol"},brake={8.5,0.5,false},steering=30,suspension={0.7,0.15,0,0.34,-0.2,0.5,0.5},seat=0.44,damage=0.3,cost=40000,modelFlags=16416,handlingFlags=5242880,lights={0,1},animation=0},
    [13935]={model=579,code="mersml63",name="Mercedes-Benz ML 63",type="car",mass=2500,turnMass=6000,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.72,0.89,0.5},transmission={5,260,40,25,"full","petrol"},brake={7,0.45,false},steering=35,suspension={1,0.05,0,0.45,-0.25,0.5,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=32,handlingFlags=17412,lights={0,1},animation=0},
    [13936]={model=421,code="kaban",name="Mercedes-Benz W140",type="car",mass=1850,turnMass=5000,drag=2.2,com={0,0,-0.1},submerged=75,traction={0.75,0.65,0.52},transmission={5,180,35,10,"rear","petrol"},brake={7.5,0.65,false},steering=30,suspension={1,0.2,0,0.27,-0.2,0.5,0.35},seat=0.24,damage=0.6,cost=18000,modelFlags=0,handlingFlags=272629760,lights={1,1},animation=0},
    [13937]={model=558,code="subarubrz",name="Subaru BRZ",type="car",mass=1400,turnMass=2998.3,drag=2,com={0,0.1,-0.3},submerged=75,traction={0.8,0.85,0.47},transmission={5,200,36,15,"rear","petrol"},brake={8,0.45,false},steering=30,suspension={1.5,0.15,0,0.28,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=3221235712,handlingFlags=67108865,lights={1,1},animation=0},
    [13938]={model=561,code="impreza",name="Subaru Impreza",type="car",mass=1400,turnMass=2725.3,drag=1.5,com={0,0,-0.25},submerged=70,traction={0.7,0.8,0.5},transmission={5,240,31.5,10,"full","petrol"},brake={11,0.51,false},steering=30,suspension={1.2,0.15,0,0.28,-0.2,0.5,0.3},seat=0.37,damage=0.72,cost=95000,modelFlags=1073750020,handlingFlags=12599296,lights={1,1},animation=1},
    [13939]={model=551,code="teslas",name="Tesla Model S",type="car",mass=1400,turnMass=2725.3,drag=1.5,com={0,0,-0.25},submerged=70,traction={0.7,0.8,0.5},transmission={5,240,33,10,"full","electric"},brake={11,0.51,false},steering=30,suspension={0.89,0.19,0,0.25,-0.1,0.5,0.4},seat=0.37,damage=0.72,cost=95000,modelFlags=1073750020,handlingFlags=12599296,lights={1,1},animation=1},
    [13940]={model=579,code="gangran",name="Gang Rancher",type="car",mass=2600,turnMass=7804.2,drag=2.5,com={0,0,-0.35},submerged=80,traction={0.7,0.85,0.54},transmission={5,195,22,5,"full","petrol"},brake={7,0.45,false},steering=35,suspension={0.8,0.08,0,0.45,-0.25,0.45,0.3},seat=0.44,damage=0.25,cost=45000,modelFlags=8224,handlingFlags=1065989,lights={0,1},animation=0},
    [13941]={model=426,code="brigham",name="Brigham",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.52},transmission={5,200,23,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={0.9,0.08,0,0.28,-0.17,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073741824,handlingFlags=270532616,lights={0,1},animation=0},
    [13942]={model=426,code="prius",name="Toyota Prius",type="car",mass=1600,turnMass=3921.3,drag=1.8,com={0,-0.4,0},submerged=75,traction={0.75,0.85,0.52},transmission={5,200,28,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1.3,0.12,0,0.28,-0.12,0.38,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073741824,handlingFlags=270532616,lights={0,1},animation=0},
    [13943]={model=402,code="mustang",name="Ford Mustang GT 2008",type="car",mass=1200,turnMass=2500,drag=1.8,com={0,-0.15,-0.2},submerged=70,traction={0.75,0.9,0.48},transmission={5,260,40,10,"rear","petrol"},brake={8,0.58,false},steering=30,suspension={1,0.13,5,0.25,-0.1,0.45,0.3},seat=0.15,damage=0.54,cost=160000,modelFlags=3221233668,handlingFlags=2113536,lights={0,0},animation=1},
    [13944]={model=579,code="urus",name="Lamborghini Urus",type="car",mass=3000,turnMass=5600,drag=2.4,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,60,50,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [13945]={model=579,code="suburbfbi",name="Chevrolet Suburban (FBI)",type="car",mass=3500,turnMass=11156.2,drag=2.2,com={0,0,-0.2},submerged=80,traction={0.8,0.8,0.52},transmission={5,200,35,15,"full","petrol"},brake={8.5,0.5,false},steering=30,suspension={0.7,0.15,0,0.34,-0.2,0.5,0.5},seat=0.44,damage=0.3,cost=40000,modelFlags=16416,handlingFlags=5242880,lights={0,1},animation=0},
    [13946]={model=560,code="bentley",name="Bentley Flying Spur Mulliner",type="car",mass=1400,turnMass=3400,drag=2.13,com={0,0.1,-0.1},submerged=75,traction={0.82,0.9,0.5},transmission={5,265,55,25,"full","petrol"},brake={10,0.5,false},steering=30,suspension={1.2,0.15,0,0.28,-0.2,0.5,0.3},seat=0.25,damage=0.3,cost=35000,modelFlags=10240,handlingFlags=67108864,lights={1,1},animation=0},
    [13947]={model=560,code="cybertruck",name="Tesla Cybertruck",type="car",mass=3000,turnMass=6000,drag=3,com={0,0.1,-0.1},submerged=75,traction={0.82,0.89,0.5},transmission={5,240,68,15,"full","petrol"},brake={10,0.5,false},steering=30,suspension={1.2,0.15,0,0.28,-0.2,0.5,0.3},seat=0.25,damage=0.2,cost=35000,modelFlags=6208,handlingFlags=68157443,lights={1,1},animation=0},
    [13948]={model=429,code="viper",name="Dodge Viper",type="car",mass=1400,turnMass=3000,drag=2,com={0,0,-0.2},submerged=70,traction={0.75,0.89,0.5},transmission={5,260,45,11,"rear","petrol"},brake={8,0.52,false},steering=34,suspension={1.2,0.15,0,0.3,-0.2,0.5,0.3},seat=0.15,damage=0.49,cost=45000,modelFlags=8196,handlingFlags=2097152,lights={1,1},animation=1},
    [13949]={model=589,code="golf32",name="Volkswagen Golf R32",type="car",mass=1400,turnMass=3000,drag=2.4,com={0,0,0},submerged=80,traction={0.75,0.9,0.49},transmission={5,210,35,35,"front","petrol"},brake={11,0.45,false},steering=30,suspension={1.3,0.15,0,0.28,-0.12,0.5,0},seat=0.25,damage=0.44,cost=35000,modelFlags=1073750016,handlingFlags=12582912,lights={1,1},animation=0},
    [13950]={model=559,code="acurarsx",name="Acura RSX 2004",type="car",mass=1500,turnMass=3600,drag=2.3,com={0,0,-0.05},submerged=75,traction={0.85,0.8,0.5},transmission={5,230,35,30,"front","petrol"},brake={10,0.45,false},steering=30,suspension={1.1,0.1,0,0.28,-0.15,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=3221227524,handlingFlags=67108864,lights={1,1},animation=1},
    [13951]={model=562,code="bmwm4g82",name="BMW M4 G82 2021",type="car",mass=1500,turnMass=3000,drag=2,com={0,0.2,-0.15},submerged=75,traction={0.67,0.89,0.5},transmission={5,260,48,55,"rear","petrol"},brake={9,0.5,false},steering=45,suspension={1,0.2,0,0.28,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=1073752068,handlingFlags=67108865,lights={1,1},animation=1},
    [13952]={model=579,code="bmwx5",name="BMW X5M",type="car",mass=2500,turnMass=6000,drag=4,com={0,0,-0.2},submerged=80,traction={0.65,0.9,0.5},transmission={5,200,55,50,"full","petrol"},brake={7,0.45,false},steering=35,suspension={1,0.1,0,0.45,-0.28,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=17412,lights={0,1},animation=0},
    [13953]={model=426,code="octavia",name="Skoda Octavia A7",type="car",mass=1500,turnMass=3000.3,drag=2,com={0,0,0},submerged=75,traction={0.75,0.85,0.52},transmission={5,240,30,35,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.5,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073741824,handlingFlags=2097152,lights={0,1},animation=0},
    [13954]={model=579,code="cullinan",name="Rolls-Royce Cullinan 2018",type="car",mass=3000,turnMass=5600,drag=2.45,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,60,57,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [13955]={model=587,code="gtr",name="Nissan GT-R (R35)",type="car",mass=1500,turnMass=3000,drag=2.2,com={0,0,-0.05},submerged=75,traction={0.7,0.95,0.5},transmission={5,260,53,35,"full","petrol"},brake={9,0.55,false},steering=30,suspension={1,0.2,0,0.3,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=1073752068,handlingFlags=0,lights={1,1},animation=0},
    [13956]={model=560,code="gt63s",name="Mercedes-Benz GT63s",type="car",mass=1800,turnMass=4000,drag=2.5,com={0,0,-0.2},submerged=75,traction={0.78,0.81,0.472},transmission={5,254.5,100,75,"rear","petrol"},brake={15,0.5,false},steering=40,suspension={1,0.15,0,0.3,-0.2,0.5,0.3},seat=0.2,damage=0.36,cost=35000,modelFlags=1073750020,handlingFlags=20971520,lights={0,1},animation=0},
    [13957]={model=494,code="s63amgcoupe",name="Mercedes-Benz S63 AMG Coupe",type="car",mass=1600,turnMass=3200,drag=1.795,com={0,0.1,-0.3},submerged=70,traction={0.85,0.8,0.48},transmission={5,220,45,35,"rear","petrol"},brake={10,0.52,false},steering=35,suspension={1,0.1,10,0.29,-0.16,0.6,0.4},seat=0.2,damage=0.56,cost=45000,modelFlags=1073750020,handlingFlags=4194304,lights={1,1},animation=0},
    [13958]={model=565,code="civic",name="Honda Civic Type R (EK9)",type="car",mass=1400,turnMass=2800,drag=2.2,com={0,0,-0.1},submerged=75,traction={0.75,0.9,0.5},transmission={5,260,35,10,"front","petrol"},brake={10,0.55,false},steering=30,suspension={1,0.15,0,0.28,-0.1,0.5,0.3},seat=0.25,damage=0.4,cost=35000,modelFlags=3221227524,handlingFlags=67108865,lights={1,1},animation=1},
    [13959]={model=560,code="cls63",name="Mercedes-Benz CLS 63 AMG",type="car",mass=1500,turnMass=3000,drag=1.45,com={0,0,-0.2},submerged=75,traction={0.73,0.9,0.5},transmission={5,260,35,30,"rear","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.1,0,0.28,-0.2,0.5,0.3},seat=0.25,damage=0.4,cost=35000,modelFlags=1073752068,handlingFlags=67108867,lights={1,1},animation=0},
    [13960]={model=445,code="a45",name="Mercedes-Benz A45 S AMG",type="car",mass=1500,turnMass=3000,drag=2.33,com={0,0.1,-0.15},submerged=75,traction={0.82,0.85,0.53},transmission={5,250,58,90,"front","petrol"},brake={10.5,0.52,true},steering=30,suspension={1,0.15,0,0.27,-0.19,0.5,0.3},seat=0.2,damage=0.36,cost=35000,modelFlags=1073752064,handlingFlags=71303168,lights={0,1},animation=0},
    [13961]={model=426,code="chargersrt",name="Dodge Charger SRT Hellcat",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,44,42.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13962]={model=579,code="tahoeciv",name="Chevrolet Tahoe",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [13963]={model=426,code="taurusciv",name="Ford Taurus",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [13964]={model=579,code="explorerciv",name="Ford Explorer",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [13965]={model=426,code="vicciv",name="Ford Crown Victoria",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [13966]={model=518,code="buccanee_flt",name="Buccaneer FlatOut",type="car",mass=1700,turnMass=4500,drag=2.2,com={0,0.3,0},submerged=70,traction={0.6,0.86,0.54},transmission={4,160,24,15,"rear","petrol"},brake={5,0.52,false},steering=35,suspension={0.8,0.08,0,0.2,-0.2,0.54,0.4},seat=0.3,damage=0.52,cost=19000,modelFlags=1077936132,handlingFlags=4,lights={1,1},animation=1},
    [13967]={model=527,code="cadrona_flt",name="Cadrona FlatOut",type="car",mass=1200,turnMass=2000,drag=2.2,com={0,0.15,-0.1},submerged=70,traction={0.7,0.86,0.5},transmission={4,160,20,5,"rear","petrol"},brake={8,0.6,false},steering=30,suspension={1.4,0.12,0,0.3,-0.08,0.5,0},seat=0.26,damage=0.5,cost=9000,modelFlags=1073741824,handlingFlags=2,lights={0,0},animation=0},
    [13968]={model=526,code="fortune_flt",name="Fortune FlatOut",type="car",mass=1700,turnMass=4166.4,drag=2,com={0,0,-0.2},submerged=70,traction={0.7,0.84,0.53},transmission={4,160,20,10,"rear","petrol"},brake={8.17,0.52,false},steering=35,suspension={1.2,0.15,0,0.3,-0.1,0.5,0.25},seat=0.3,damage=0.52,cost=19000,modelFlags=1073741824,handlingFlags=4,lights={1,1},animation=0},
    [13969]={model=466,code="glendale_flt",name="Glendale FlatOut",type="car",mass=1600,turnMass=4000,drag=2.5,com={0,0,0.05},submerged=75,traction={0.6,0.84,0.52},transmission={5,160,22,15,"rear","petrol"},brake={6.2,0.55,false},steering=30,suspension={0.8,0.07,0,0.35,-0.22,0.5,0.5},seat=0.23,damage=0.4,cost=20000,modelFlags=0,handlingFlags=276824066,lights={1,1},animation=0},
    [13970]={model=546,code="intruder_flt",name="Intruder FlatOut",type="car",mass=1800,turnMass=4350,drag=2,com={0,0,0},submerged=70,traction={0.7,0.8,0.49},transmission={5,160,18,25,"rear","petrol"},brake={5.4,0.6,false},steering=30,suspension={1,0.09,0,0.32,-0.15,0.54,0},seat=0.26,damage=0.54,cost=19000,modelFlags=0,handlingFlags=2,lights={0,3},animation=0},
    [13971]={model=517,code="majestic_flt",name="Majestic FlatOut",type="car",mass=1400,turnMass=3267.8,drag=2.2,com={0,0.1,-0.1},submerged=75,traction={0.75,0.8,0.52},transmission={5,165,22,10,"rear","petrol"},brake={7,0.55,false},steering=30,suspension={1.3,0.13,0,0.27,-0.15,0.5,0.3},seat=0.2,damage=0.56,cost=35000,modelFlags=4194304,handlingFlags=272629760,lights={0,1},animation=0},
    [13972]={model=475,code="sabre_flt",name="Sabre FlatOut",type="car",mass=1700,turnMass=4000,drag=2,com={0,0.1,0},submerged=70,traction={0.7,0.8,0.53},transmission={4,160,24,10,"rear","petrol"},brake={8,0.52,false},steering=35,suspension={1.3,0.08,5,0.3,-0.2,0.5,0.25},seat=0.25,damage=0.52,cost=19000,modelFlags=0,handlingFlags=268435462,lights={1,1},animation=0},
    [13973]={model=439,code="stallion_flt",name="Stalion FlatOut",type="car",mass=1600,turnMass=3921.3,drag=2,com={0,0,-0.15},submerged=70,traction={0.8,0.75,0.55},transmission={4,160,23,5,"rear","petrol"},brake={8.17,0.52,false},steering=35,suspension={1.2,0.1,0,0.3,-0.2,0.5,0},seat=0.3,damage=0.64,cost=19000,modelFlags=10240,handlingFlags=4,lights={1,1},animation=0},
    [13974]={model=549,code="tampa_flt",name="Tampa FlatOut",type="car",mass=1700,turnMass=4166.4,drag=2.5,com={0,0.15,0},submerged=70,traction={0.6,0.85,0.52},transmission={4,160,24,10,"rear","petrol"},brake={8.17,0.52,false},steering=35,suspension={0.7,0.08,3,0.3,-0.16,0.5,0.5},seat=0.3,damage=0.52,cost=19000,modelFlags=1073741828,handlingFlags=4,lights={1,1},animation=1},
    [13975]={model=576,code="tornado_flt",name="Tornado FlatOut",type="car",mass=1700,turnMass=4166.4,drag=2,com={0,-0.1,0.1},submerged=70,traction={0.75,0.75,0.52},transmission={4,160,20,10,"rear","petrol"},brake={6,0.55,false},steering=35,suspension={0.8,0.08,0,0.3,-0.15,0.5,0.25},seat=0.3,damage=0.52,cost=19000,modelFlags=2228224,handlingFlags=33619968,lights={1,1},animation=0},
    [13976]={model=491,code="virgo_flt",name="Virgo FlatOut",type="car",mass=1700,turnMass=3435.4,drag=2,com={0,0,-0.1},submerged=70,traction={0.7,0.86,0.5},transmission={4,160,18,15,"rear","petrol"},brake={7,0.5,false},steering=32,suspension={0.8,0.1,0,0.31,-0.15,0.5,0.5},seat=0.26,damage=0.85,cost=9000,modelFlags=1073741824,handlingFlags=268435456,lights={0,0},animation=0},
    [13977]={model=421,code="washing_flt",name="Washington FlatOut",type="car",mass=1850,turnMass=5000,drag=2.2,com={0,0,-0.1},submerged=75,traction={0.75,0.65,0.52},transmission={5,180,21,10,"rear","petrol"},brake={7.5,0.65,false},steering=30,suspension={1,0.2,0,0.27,-0.2,0.5,0.35},seat=0.24,damage=0.6,cost=18000,modelFlags=0,handlingFlags=272629760,lights={1,1},animation=0},
    [13978]={model=445,code="cheburek",name="Rune Cheburek",type="car",mass=1500,turnMass=3200,drag=2.7,com={0,0.3,-0.15},submerged=75,traction={0.6,0.9,0.5},transmission={5,200,30,25,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.2,0,0.28,-0.1,0.5,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073743872,handlingFlags=2097162,lights={0,1},animation=0},
    [13979]={model=490,code="escalade22",name="Cadilac Escalade 2022",type="car",mass=3000,turnMass=6000,drag=2.45,com={0,-0.05,-0.2},submerged=80,traction={0.71,0.85,0.5},transmission={5,260,45,1,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.2,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [13980]={model=451,code="lafera",name="Ferrari LaFerrari",type="car",mass=1500,turnMass=3000,drag=1.9,com={0,-0.3,-0.2},submerged=70,traction={0.78,0.86,0.45},transmission={5,270,53,35,"full","petrol"},brake={23,0.51,false},steering=30,suspension={1.2,0.19,0,0.15,-0.2,0.5,0.4},seat=0.17,damage=0.75,cost=95000,modelFlags=1073750020,handlingFlags=12616707,lights={1,1},animation=1},
    [13981]={model=558,code="sc300",name="Lexus SC 300",type="car",mass=1500,turnMass=3000,drag=2.2,com={0,0.1,-0.3},submerged=75,traction={0.7,0.9,0.48},transmission={5,250,45,20,"rear","petrol"},brake={15,0.45,false},steering=40,suspension={1.2,0.2,0,0.28,-0.1,0.5,0.4},seat=0.25,damage=0.6,cost=35000,modelFlags=3221235712,handlingFlags=67108865,lights={1,1},animation=0},
    [13982]={model=554,code="holdengts",name="Holden HSV GTS Maloo",type="car",mass=2500,turnMass=3500,drag=2.55,com={0,0,-0.1},submerged=85,traction={0.75,0.8,0.47},transmission={5,250,45,20,"rear","petrol"},brake={15,0.45,false},steering=35,suspension={1.2,0.2,0,0.28,-0.24,0.5,0.4},seat=0.25,damage=0.3,cost=35000,modelFlags=1073750016,handlingFlags=70254592,lights={1,1},animation=0},
    [13983]={model=526,code="tiburon",name="Hyundai Tiburon",type="car",mass=1500,turnMass=3000,drag=2.1,com={0,0.2,-0.1},submerged=70,traction={0.8,0.95,0.52},transmission={5,250,45,20,"front","petrol"},brake={13,0.8,false},steering=30,suspension={1.2,0.2,0,0.31,-0.15,0.57,0.4},seat=0.26,damage=0.5,cost=9000,modelFlags=1073750016,handlingFlags=1,lights={0,0},animation=0},
    [13984]={model=541,code="720s",name="McLaren 720s Spider",type="car",mass=1200,turnMass=2400,drag=1.9,com={0,-0.15,-0.2},submerged=70,traction={0.8,0.95,0.48},transmission={5,270,53,35,"rear","petrol"},brake={21,0.58,false},steering=35,suspension={1.2,0.19,0,0.25,-0.1,0.45,0.3},seat=0.15,damage=0.5,cost=105000,modelFlags=3221233668,handlingFlags=2113538,lights={0,0},animation=1},
    [13985]={model=596,code="chargerls1",name="Dodge Charger LSPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13986]={model=596,code="chargerls2",name="Dodge Charger LSSD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13987]={model=596,code="chargerls3",name="Dodge Charger LSCPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13988]={model=597,code="chargersf1",name="Dodge Charger SFPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13989]={model=597,code="chargersf2",name="Dodge Charger SFPDv2",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13990]={model=597,code="chargersf3",name="Dodge Charger SFSD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13991]={model=598,code="chargerlv1",name="Dodge Charger LVMPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13992]={model=598,code="chargerlv2",name="Dodge Charger NLVPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13993]={model=598,code="chargerlv3",name="Dodge Charger SAHP",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13994]={model=426,code="chargerfbi",name="Dodge Charger FBI",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,0,0},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34.5,33.5,"rear","petrol"},brake={10,0.53,false},steering=37,suspension={1.2,0.15,0,0.28,-0.12,0.55,0.25},seat=0.2,damage=0.2,cost=25000,modelFlags=1073750020,handlingFlags=67108865,lights={0,1},animation=0},
    [13995]={model=490,code="explorerls1",name="Ford Explorer LSPD",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [13996]={model=490,code="explorerls2",name="Ford Explorer LSSD",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [13997]={model=490,code="explorerls3",name="Ford Explorer LSCPD",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [13998]={model=490,code="explorersf1",name="Ford Explorer SFPD",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [13999]={model=490,code="explorersf2",name="Ford Explorer SFPDv2",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [14000]={model=490,code="explorersf3",name="Ford Explorer SFSD",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [14001]={model=490,code="explorerlv1",name="Ford Explorer LVMPD",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [14002]={model=490,code="explorerlv2",name="Ford Explorer NLVPD",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [14003]={model=490,code="explorerlv3",name="Ford Explorer SAHP",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [14004]={model=490,code="explorerfbi",name="Ford Explorer FBI",type="car",mass=3000,turnMass=5800,drag=1.7,com={0,-0.01,-0.05},submerged=80,traction={0.65,0.8,0.485},transmission={5,260,30,29,"full","petrol"},brake={10,0.5,false},steering=35,suspension={1,0.2,0,0.45,-0.21,0.5,0.25},seat=0.44,damage=0.25,cost=40000,modelFlags=3221233664,handlingFlags=2097152,lights={0,1},animation=0},
    [14005]={model=596,code="vicls1",name="Ford Crown Victoria LSPD",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14006]={model=596,code="vicls2",name="Ford Crown Victoria LSSD",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14007]={model=596,code="vicls3",name="Ford Crown Victoria LSCPD",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14008]={model=597,code="vicsf1",name="Ford Crown Victoria SFPD",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14009]={model=597,code="vicsf2",name="Ford Crown Victoria SFPDv2",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14010]={model=597,code="vicsf3",name="Ford Crown Victoria SFSD",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14011]={model=598,code="viclv1",name="Ford Crown Victoria LVMPD",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14012]={model=598,code="viclv2",name="Ford Crown Victoria NLVPD",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14013]={model=598,code="viclv3",name="Ford Crown Victoria SAHP",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14014]={model=426,code="vicfbi",name="Ford Crown Victoria FBI",type="car",mass=1600,turnMass=4500,drag=2,com={0,0.3,-0.1},submerged=75,traction={0.75,0.85,0.5},transmission={5,200,25,10,"rear","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.12,0,0.28,-0.12,0.55,0},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097160,lights={0,1},animation=0},
    [14015]={model=490,code="tahoels1",name="Chevrolet Tahoe LSPD",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14016]={model=490,code="tahoels2",name="Chevrolet Tahoe LSSD",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14017]={model=490,code="tahoels3",name="Chevrolet Tahoe LSCSD",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14018]={model=490,code="tahoesf1",name="Chevrolet Tahoe SFPD",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14019]={model=490,code="tahoesf2",name="Chevrolet Tahoe SFPDv2",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14020]={model=490,code="tahoesf3",name="Chevrolet Tahoe SFSD",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14021]={model=490,code="tahoelv1",name="Chevrolet Tahoe LVMPD",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14022]={model=490,code="tahoelv2",name="Chevrolet Tahoe NLVPD",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14023]={model=490,code="tahoelv3",name="Chevrolet Tahoe SAHP",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14024]={model=490,code="tahoefbi",name="Chevrolet Tahoe FBI",type="car",mass=3000,turnMass=5600,drag=2.5,com={0,0,-0.2},submerged=80,traction={0.75,0.95,0.5},transmission={5,260,40,37,"full","petrol"},brake={10,0.5,true},steering=35,suspension={1,0.2,0,0.45,-0.21,0.45,0.3},seat=0.44,damage=0.35,cost=40000,modelFlags=1073750048,handlingFlags=1065988,lights={0,1},animation=0},
    [14025]={model=596,code="taurusls1",name="Ford Taurus LSPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14026]={model=596,code="taurusls2",name="Ford Taurus LSSD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14027]={model=596,code="taurusls3",name="Ford Taurus LSCPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14028]={model=597,code="taurussf1",name="Ford Taurus SFPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14029]={model=597,code="taurussf2",name="Ford Taurus SFPDv2",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14030]={model=597,code="taurussf3",name="Ford Taurus SFSD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14031]={model=598,code="tauruslv1",name="Ford Taurus LVMPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14032]={model=598,code="tauruslv2",name="Ford Taurus NLVPD",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14033]={model=598,code="tauruslv3",name="Ford Taurus SAHP",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14034]={model=426,code="taurusfbi",name="Ford Taurus Unmarked",type="car",mass=1600,turnMass=3200,drag=1.8,com={0,-0.01,-0.1},submerged=75,traction={0.8,0.82,0.502},transmission={5,260,34,34,"front","petrol"},brake={10,0.53,false},steering=35,suspension={1,0.15,0,0.28,-0.13,0.55,0.3},seat=0.2,damage=0.24,cost=25000,modelFlags=1073750016,handlingFlags=2097152,lights={0,1},animation=0},
    [14035]={model=402,code="camarofbi",name="Chevrolet Camaro SS 2006 FBI",type="car",mass=1600,turnMass=4000,drag=2.2,com={0,0.3,-0.15},submerged=85,traction={0.7,0.9,0.45},transmission={5,270,50,5,"rear","petrol"},brake={6,0.55,false},steering=30,suspension={0.8,0.08,0,0.28,-0.24,0.59,0.4},seat=0.25,damage=0.5,cost=110000,modelFlags=10240,handlingFlags=2097152,lights={1,1},animation=0},
    [14036]={model=521,code="ducatistr",name="Ducati Streetfighter V4S 2024",type="bike",mass=500,turnMass=200,drag=4,com={0,0,0},submerged=103,traction={1.8,0.9,0.48},transmission={5,260,80,13,"rear","petrol"},brake={17,0.5,false},steering=32,suspension={0.65,0.5,0,0.05,-0.11,0.5,0.03},seat=0,damage=0.24,cost=10000,modelFlags=16785408,handlingFlags=0,lights={1,1},animation=4},
    [14037]={model=586,code="1200rt",name="BMW R1200RT 2014",type="bike",mass=700,turnMass=270,drag=3.7,com={0,-0.1,-0.15},submerged=103,traction={1.7,0.9,0.46},transmission={5,250,70,12,"rear","petrol"},brake={16.5,0.47,false},steering=35,suspension={0.75,0.21,0,0.15,-0.16,0.5,0},seat=0,damage=0.15,cost=10000,modelFlags=16777216,handlingFlags=0,lights={1,1},animation=4},
    [14038]={model=579,code="rangerover",name="Land Rover Range Rover",type="car",mass=3100,turnMass=6200,drag=2,com={0,0.2,0},submerged=75,traction={0.73,0.88,0.5},transmission={5,260,45,55,"full","petrol"},brake={10,0.6,true},steering=30,suspension={0.85,0.2,0,0.35,-0.17,0.5,0.3},seat=0.44,damage=0.4,cost=35000,modelFlags=1073752064,handlingFlags=70254592,lights={0,1},animation=0},
    [14039]={model=579,code="roverarm",name="Land Rover Range Rover",type="car",mass=3100,turnMass=6200,drag=2,com={0,0.2,0},submerged=75,traction={0.73,0.88,0.5},transmission={5,260,45,125,"full","petrol"},brake={10,0.6,true},steering=30,suspension={0.85,0.2,0,0.35,-0.17,0.5,0.3},seat=0.44,damage=0.4,cost=35000,modelFlags=1073752064,handlingFlags=70254592,lights={0,1},animation=0},
    [14040]={model=558,code="eclipse",name="Mitsubishi Eclipse GTS Coupe",type="car",mass=1400,turnMass=2800,drag=1.6,com={0,0.1,-0.2},submerged=75,traction={0.75,0.83,0.53},transmission={5,200,31.2,40,"front","petrol"},brake={10,0.45,false},steering=35,suspension={1,0.15,0,0.28,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=3221227520,handlingFlags=67108864,lights={1,1},animation=0},
    [14041]={model=541,code="wraith",name="Rolls-Royce Wraith",type="car",mass=2000,turnMass=4000,drag=2.35,com={0,-0.15,-0.2},submerged=70,traction={0.83,0.9,0.49},transmission={5,250,60,55,"rear","petrol"},brake={11,0.58,true},steering=35,suspension={0.8,0.2,0,0.25,-0.15,0.51,0.3},seat=0.15,damage=0.5,cost=105000,modelFlags=3221233668,handlingFlags=16384,lights={0,0},animation=1},
    [14042]={model=562,code="350z",name="Nissan 350Z",type="car",mass=1500,turnMass=4000,drag=1.6,com={0,0.12,-0.15},submerged=75,traction={0.7,0.9,0.53},transmission={5,200,30,30,"rear","petrol"},brake={9,0.5,false},steering=35,suspension={1,0.2,0,0.25,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=1073752064,handlingFlags=67108864,lights={1,1},animation=1},
    [14043]={model=602,code="finikg35",name="Infiniti G35",type="car",mass=1500,turnMass=3400,drag=1.8,com={0,-0.05,-0.15},submerged=75,traction={0.7,0.85,0.48},transmission={5,200,35,85,"rear","petrol"},brake={8,0.5,false},steering=40,suspension={1,0.2,0,0.28,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=1073752068,handlingFlags=67108865,lights={1,1},animation=1},
    [14044]={model=477,code="mazdarx7",name="Mazda RX-7",type="car",mass=1400,turnMass=3000,drag=1.8,com={0,0.2,-0.1},submerged=70,traction={0.7,0.8,0.5},transmission={5,250,37,60,"rear","petrol"},brake={11.1,0.52,false},steering=30,suspension={1,0.2,0,0.2,-0.15,0.5,0.3},seat=0.24,damage=0.6,cost=45000,modelFlags=4,handlingFlags=79708160,lights={1,1},animation=0},
    [14045]={model=426,code="audiv8",name="Audi V8 D11",type="car",mass=2000,turnMass=4000,drag=1.9,com={0,-0.15,-0.15},submerged=75,traction={0.75,0.75,0.45},transmission={5,200,30,55,"full","petrol"},brake={10,0.5,false},steering=30,suspension={0.7,0.15,0,0.18,-0.18,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=2048,handlingFlags=3145728,lights={1,1},animation=0},
    [14046]={model=415,code="astondb9",name="Aston Martin DB9",type="car",mass=1700,turnMass=3400,drag=1.8,com={0,-0.15,-0.3},submerged=70,traction={0.8,0.85,0.48},transmission={5,250,40,60,"rear","petrol"},brake={15,0.48,false},steering=37,suspension={1,0.2,0,0.1,-0.15,0.5,0.2},seat=0.4,damage=0.54,cost=105000,modelFlags=3221233668,handlingFlags=0,lights={0,0},animation=1},
    [14047]={model=429,code="xtype",name="Xtype",type="car",mass=1300,turnMass=2600,drag=2.3,com={0,0,0},submerged=75,traction={0.75,0.85,0.48},transmission={5,220,40,35,"rear","petrol"},brake={15,0.45,false},steering=40,suspension={1.2,0.2,0,0.28,-0.1,0.5,0.3},seat=0.25,damage=0.6,cost=35000,modelFlags=3221235712,handlingFlags=67108864,lights={1,1},animation=0},
    [14048]={model=562,code="silvia15",name="Nissan Silvia S15",type="car",mass=1500,turnMass=3800,drag=1.7,com={0,0.3,-0.2},submerged=75,traction={0.68,0.9,0.5},transmission={5,250,34,50,"rear","petrol"},brake={10,0.45,false},steering=40,suspension={1,0.2,0,0.3,-0.1,0.5,0.3},seat=0.25,damage=0.55,cost=35000,modelFlags=1073743876,handlingFlags=67108867,lights={1,1},animation=1},
    [14049]={model=507,code="bmwm8",name="BMW M8 Gran Coupe",type="car",mass=2300,turnMass=4800,drag=2.2,com={0,-0.15,-0.1},submerged=75,traction={0.78,0.8,0.51},transmission={5,256,99,110,"rear","petrol"},brake={18,0.5,true},steering=42,suspension={1,0.22,0,0.27,-0.08,0.5,0.3},seat=0.2,damage=0.35,cost=35000,modelFlags=1073750016,handlingFlags=20971520,lights={0,1},animation=0},
    [14050]={model=404,code="uazik",name="Rune Kremlin",type="car",mass=1400,turnMass=2800,drag=3,com={0,0,-0.1},submerged=85,traction={0.7,0.8,0.5},transmission={5,160,24,15,"full","diesel"},brake={8,0.5,false},steering=35,suspension={0.9,0.08,0,0.4,-0.2,0.5,0.3},seat=0.18,damage=0.3,cost=25000,modelFlags=2080,handlingFlags=3145728,lights={0,1},animation=0},
}

-- ============================================================================
-- Launcher emulation (SRP)
-- ============================================================================

local CLIENT_VERSION = "SRP-1.0.0"

function sampev.onSendClientJoin(version, mod, nickname, challenge_response, join_auth_key, clientVer, challenge_response2)
    return {version, mod, nickname, challenge_response, join_auth_key, CLIENT_VERSION, challenge_response2}
end

local launcherType, launcherTexts = {}, {}

-- ============================================================================
-- Launcher state (custom packet 223)
-- ============================================================================

local launcherData, vehicleData

function resetLauncherData()
    launcherData = {
        player = {
            satiety = nil,
            srpCoins = nil,
            hasDisease = false,
            hasFracture = false,
        },
        vehicle = {
            fuel = nil,
            speedLimit = nil,
        },
        lastVehicleId = nil,
        packets = {},
        latest = {},
    }
    vehicleData = {}
end
resetLauncherData()

function memoryToHexString(addr, size)
    local p, bytes = ffi.cast("uint8_t*", addr), {}
    for i = 0, size - 1 do
        bytes[#bytes + 1] = string.format("%02X", p[i])
    end
    return table.concat(bytes, " ")
end

function getPlayerCar()
    local car = storeCarCharIsInNoSave(PLAYER_PED)
    if car and car ~= 0 then return car end
end

function getCurrentSampVehicleId()
    local car = getPlayerCar()
    if not car then return nil end
    local ok, id = sampGetVehicleIdByCarHandle(car)
    if not ok then return nil end
    launcherData.lastVehicleId = id
    return id
end

function clearVehicleState(v)
    v.fuel = nil
    v.speedLimit = nil
end

function ensureVehicleData(sampId)
    local d = vehicleData[sampId]
    if not d then
        d = {}
        vehicleData[sampId] = d
    end

    local typeId = launcherType[sampId]
    if typeId and d.launcherId ~= typeId then
        clearVehicleState(d)
        d.launcherId = typeId
    end

    return d
end

function getActiveVehicleData()
    local id = getCurrentSampVehicleId() or launcherData.lastVehicleId
    if not id then return nil end
    return ensureVehicleData(id)
end

function setLauncherVehicleField(field, value)
    launcherData.vehicle[field] = value
    local d = getActiveVehicleData()
    if d then d[field] = value end
end

function addLauncherPacketLog(ptype, subtype, dataPtr, bytes)
    local entry = {
        type = ptype,
        subtype = subtype,
        hex = memoryToHexString(dataPtr + 1, math.max(bytes - 1, 0)),
    }

    launcherData.packets[#launcherData.packets + 1] = entry
    launcherData.latest[ptype] = entry
    if #launcherData.packets > 100 then
        table.remove(launcherData.packets, 1)
    end
end

function parseLauncherPacket(bs)
    local dataPtr = raknetBitStreamGetDataPtr(bs)
    local bytes = raknetBitStreamGetNumberOfBytesUsed(bs)

    raknetBitStreamIgnoreBits(bs, 8)
    local ptype = raknetBitStreamReadInt8(bs)
    local subtype = nil

    if ptype == 2 or ptype == 3 then
        subtype = raknetBitStreamReadInt8(bs)
    end

    if ptype == 2 then
        if subtype == 3 then
            setLauncherVehicleField("fuel", raknetBitStreamReadInt16(bs))
        elseif subtype == 4 then
            setLauncherVehicleField("speedLimit", raknetBitStreamReadBool(bs))
        end
    elseif ptype == 3 then
        launcherData.player.hasFracture = bit.band(subtype, 64) ~= 0
        launcherData.player.hasDisease = bit.band(subtype, 128) ~= 0
    elseif ptype == 4 then
        launcherData.player.srpCoins = raknetBitStreamReadInt32(bs)
    elseif ptype == 5 then
        launcherData.player.satiety = raknetBitStreamReadInt16(bs)
    end

    addLauncherPacketLog(ptype, subtype, dataPtr, bytes)
end

function processLauncherPacket(bs)
    local readOffset = raknetBitStreamGetReadOffset(bs)
    local ok, err = pcall(parseLauncherPacket, bs)
    raknetBitStreamSetReadOffset(bs, readOffset)
    if not ok then
        print("srp_launcher: packet 223 error: " .. tostring(err))
    end
end

function resetCurrentVehicleState()
    clearVehicleState(launcherData.vehicle)
    local d = vehicleData[launcherData.lastVehicleId]
    if d then clearVehicleState(d) end
    launcherData.lastVehicleId = nil
end

addEventHandler("onReceivePacket", function(id, bs)
    if id ~= 223 then return end
    processLauncherPacket(bs)
end)

function createLauncherText(id, typeId, name)
    for _ = 1, 20 do
        wait(100)
        if launcherType[id] ~= typeId then return end
        if sampGetCarHandleBySampVehicleId(id) then
            if not launcherTexts[id] then
                launcherTexts[id] = sampCreate3dText(name, 0x64FFFFFF, 0.0, 0.0, 0.0, 15, false, -1, id)
            end
            return
        end
    end
end

function sampev.onVehicleStreamIn(id, data)
    if data.type <= 611 then
        launcherType[id] = nil
        local d = vehicleData[id]
        if d then d.launcherId = nil end
        return
    end
    local info = vehicles[data.type]
    launcherType[id] = data.type
    ensureVehicleData(id)
    lua_thread.create(createLauncherText, id, data.type, info and info.name or "Unknown launcher vehicle")
    data.type = info and info.model or 579
    return {id, data}
end

function sampev.onVehicleStreamOut(id)
    launcherType[id] = nil
    if launcherTexts[id] then
        sampDestroy3dText(launcherTexts[id])
        launcherTexts[id] = nil
    end
end

function sampev.onInitGame()
    launcherType, launcherTexts = {}, {}
    resetLauncherData()
end

local CFG = {
    player  = { anchor = "tr", x = 26,  y = 340 },
    vehicle = { anchor = "br", x = 26,  y = 26 },
    speedMultiplier = 2.0,
    fontName = "Arial",
    satietyMax = 100,
    satietyBlink = 5,
    fuelMax = 200,
    fuelBlink = 20,
    hpMin = 300,
    hpMax = 1000,
    minScale = 0.75,
    hideWhenPaused = true,
}

local HUD_ICON_B64 = {}

local COL = {
    bg       = 0xCC0E1118,
    border   = 0x24FFFFFF,
    divider  = 0x1FFFFFFF,
    track    = 0x26FFFFFF,
    chipIdle = 0x14FFFFFF,
    text     = 0xFFF3F5F9,
    dim      = 0xFF8B94A6,
    off      = 0xFF566074,
    gold     = 0xFFFFC94D,
    red      = 0xFFF87171,
    yellow   = 0xFFFACC15,
    green    = 0xFF4ADE80,
    fracture = 0xFFFF6B6B,
    disease  = 0xFFB794F6,
    engine   = 0xFF4ADE80,
    locked   = 0xFFFBBF24,
    limiter  = 0xFF38BDF8,
}

local HUD = {
    tex = {}, texData = {}, fonts = {},
    scale = 0, sh = 0,
    ox = 0, oy = 0, S = 1, alpha = 1,
    vis = 0, lastClock = nil,
    sat = 0, fuel = 0, hp = 0, vehKey = nil,
    veh = nil,
    lastError = nil,
}

-- ----------------------------------------------------------------------------
-- Utils
-- ----------------------------------------------------------------------------

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64MAP = {}
for i = 1, 64 do B64MAP[B64:byte(i)] = i - 1 end

function b64decode(data)
    local out, n, acc, bits = {}, 0, 0, 0
    for i = 1, #data do
        local v = B64MAP[data:byte(i)]
        if v then
            acc = acc * 64 + v
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local p = 2 ^ bits
                local byte = math.floor(acc / p)
                acc = acc - byte * p
                n = n + 1
                out[n] = string.char(byte)
            end
        end
    end
    return table.concat(out)
end

function clamp(v, a, b)
    if v < a then return a elseif v > b then return b end
    return v
end

function mulAlpha(color, k)
    local a = math.floor(bit.band(bit.rshift(color, 24), 255) * clamp(k, 0, 1) + 0.5)
    return a * 16777216 + bit.band(color, 0xFFFFFF)
end

function colorChannel(c, shift)
    return bit.band(bit.rshift(c, shift), 255)
end

function lerpColor(c1, c2, t)
    t = clamp(t, 0, 1)
    local r = math.floor(colorChannel(c1, 16) + (colorChannel(c2, 16) - colorChannel(c1, 16)) * t + 0.5)
    local g = math.floor(colorChannel(c1, 8)  + (colorChannel(c2, 8)  - colorChannel(c1, 8))  * t + 0.5)
    local b = math.floor(colorChannel(c1, 0)  + (colorChannel(c2, 0)  - colorChannel(c1, 0))  * t + 0.5)
    return 0xFF000000 + r * 65536 + g * 256 + b
end

function levelColor(f)
    f = clamp(f, 0, 1)
    if f < 0.5 then return lerpColor(COL.red, COL.yellow, f / 0.5) end
    return lerpColor(COL.yellow, COL.green, (f - 0.5) / 0.5)
end

function pulse(speed, lo)
    return lo + (1 - lo) * (0.5 + 0.5 * math.sin(os.clock() * speed))
end

function fmtInt(n)
    local s = tostring(math.floor(math.abs(n))):reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")
    return (n < 0 and "-" or "") .. s
end

function pick(a, b)
    if a ~= nil then return a end
    return b
end

function loadTextures()
    for name, b64 in pairs(HUD_ICON_B64) do
        if not HUD.tex[name] then
            local data = b64decode(b64)
            HUD.texData[name] = data
            local ok, t = pcall(renderLoadTextureFromFileInMemory, memory.strptr(data), #data)
            if ok and t then HUD.tex[name] = t end
        end
    end
end

function releaseFonts()
    for k, f in pairs(HUD.fonts) do
        pcall(renderReleaseFont, f)
        HUD.fonts[k] = nil
    end
end

function buildFonts(S)
    releaseFonts()
    local name = CFG.fontName
    HUD.fonts.speed = renderCreateFont(name, math.floor(27 * S + 0.5), 1)
    HUD.fonts.val   = renderCreateFont(name, math.floor(11 * S + 0.5), 1)
    HUD.fonts.lbl   = renderCreateFont(name, math.floor(7.5 * S + 0.5), 1)
end

function X(v) return math.floor(HUD.ox + v * HUD.S + 0.5) end
function Y(v) return math.floor(HUD.oy + v * HUD.S + 0.5) end

function fade(c)
    if HUD.alpha >= 0.999 then return c end
    return mulAlpha(c, HUD.alpha)
end

function fillBox(x, y, w, h, c)
    local x1, y1, x2, y2 = X(x), Y(y), X(x + w), Y(y + h)
    local pw, ph = x2 - x1, y2 - y1
    if w > 0 and pw < 1 then pw = 1 end
    if h > 0 and ph < 1 then ph = 1 end
    if pw > 0 and ph > 0 then renderDrawBox(x1, y1, pw, ph, fade(c)) end
end

function roundRect(x, y, w, h, r, c)
    local x1, y1, x2, y2 = X(x), Y(y), X(x + w), Y(y + h)
    local pw, ph = x2 - x1, y2 - y1
    if pw <= 0 or ph <= 0 then return end
    c = fade(c)
    local rp = math.min(math.floor(r * HUD.S + 0.5), math.floor(pw / 2), math.floor(ph / 2))
    local t = HUD.tex
    if rp < 1 or not (t.corner_tl and t.corner_tr and t.corner_bl and t.corner_br) then
        renderDrawBox(x1, y1, pw, ph, c)
        return
    end
    renderDrawBox(x1 + rp, y1, pw - 2 * rp, ph, c)
    if ph - 2 * rp > 0 then
        renderDrawBox(x1, y1 + rp, rp, ph - 2 * rp, c)
        renderDrawBox(x2 - rp, y1 + rp, rp, ph - 2 * rp, c)
    end
    renderDrawTexture(t.corner_tl, x1,      y1,      rp, rp, 0, c)
    renderDrawTexture(t.corner_tr, x2 - rp, y1,      rp, rp, 0, c)
    renderDrawTexture(t.corner_bl, x1,      y2 - rp, rp, rp, 0, c)
    renderDrawTexture(t.corner_br, x2 - rp, y2 - rp, rp, rp, 0, c)
end

function icon(name, x, y, size, c)
    local t = HUD.tex["icon_" .. name]
    if not t then return end
    local x1, y1, x2, y2 = X(x), Y(y), X(x + size), Y(y + size)
    renderDrawTexture(t, x1, y1, x2 - x1, y2 - y1, 0, fade(c))
end

function fontH(font) return renderGetFontDrawHeight(font) / HUD.S end
function textW(font, s) return renderGetFontDrawTextLength(font, s) / HUD.S end

function text(font, s, x, y, c, align)
    local px, py = X(x), Y(y)
    if align == "r" then
        px = px - renderGetFontDrawTextLength(font, s)
    elseif align == "c" then
        px = px - math.floor(renderGetFontDrawTextLength(font, s) / 2)
    end
    local so = math.max(1, math.floor(HUD.S + 0.5))
    renderFontDrawText(font, s, px + so, py + so, fade(0x99000000))
    renderFontDrawText(font, s, px, py, fade(c))
end

function bar(x, y, w, h, frac, c)
    roundRect(x, y, w, h, h / 2, COL.track)
    frac = clamp(frac, 0, 1)
    if frac > 0.001 then
        roundRect(x, y, math.max(w * frac, h), h, h / 2, c)
    end
end

function chip(x, y, size, name, active, color, glow)
    local bg = active and mulAlpha(color, 0.20 * (glow or 1)) or COL.chipIdle
    roundRect(x, y, size, size, size * 0.3, bg)
    local isz = size * 0.58
    icon(name, x + (size - isz) / 2, y + (size - isz) / 2, isz,
        active and mulAlpha(color, glow or 1) or COL.off)
end

function panelBackground(w, h)
    roundRect(0, 0, w, h, 12, COL.border)
    roundRect(1, 1, w - 2, h - 2, 11, COL.bg)
end

function placePanel(cfg, w, h, sw, sh)
    local S = HUD.S
    local pw, ph = math.floor(w * S + 0.5), math.floor(h * S + 0.5)
    local mx, my = math.floor(cfg.x * S + 0.5), math.floor(cfg.y * S + 0.5)
    local a = cfg.anchor
    local ox = (a == "br" or a == "tr") and (sw - mx - pw) or mx
    local oy = (a == "bl" or a == "br") and (sh - my - ph) or my
    return ox, oy
end

-- ----------------------------------------------------------------------------
-- Player panel
-- ----------------------------------------------------------------------------

function drawPlayerPanel(sw, sh, dt)
    local p = launcherData.player
    local fv, fl = HUD.fonts.val, HUD.fonts.lbl
    local valH, lblH = fontH(fv), fontH(fl)

    local pad, gap, panelH = 14, 16, 48
    local icoS = 22
    local coinsStr = p.srpCoins ~= nil and fmtInt(p.srpCoins) or "--"
    local coinsLbl = "SRP COINS"
    local coinW = icoS + 9 + math.max(textW(fv, coinsStr), textW(fl, coinsLbl))
    local satBarW = 64
    local satW = icoS + 9 + satBarW
    local chipS, chipGap = 30, 6
    local statusW = chipS * 2 + chipGap
    local panelW = pad + coinW + gap + 1 + gap + satW + gap + 1 + gap + statusW + pad

    HUD.ox, HUD.oy = placePanel(CFG.player, panelW, panelH, sw, sh)
    panelBackground(panelW, panelH)

    local textBlockH = valH + lblH - 2
    local ty = (panelH - textBlockH) / 2
    local x = pad

    icon("coin", x, (panelH - icoS) / 2, icoS, COL.gold)
    text(fv, coinsStr, x + icoS + 9, ty, COL.text)
    text(fl, coinsLbl, x + icoS + 9, ty + valH - 2, COL.dim)
    x = x + coinW + gap
    fillBox(x, 12, 1, panelH - 24, COL.divider)
    x = x + 1 + gap

    local satFrac = p.satiety ~= nil and clamp(p.satiety / CFG.satietyMax, 0, 1) or 0
    HUD.sat = HUD.sat + (satFrac - HUD.sat) * (1 - math.exp(-dt * 8))
    local satCol = p.satiety ~= nil and levelColor(HUD.sat) or COL.off
    local satGlow = (p.satiety ~= nil and p.satiety <= CFG.satietyBlink) and pulse(7, 0.2) or 1
    icon("food", x, (panelH - icoS) / 2, icoS, mulAlpha(satCol, satGlow))
    text(fv, p.satiety ~= nil and tostring(p.satiety) or "--", x + icoS + 9, ty, COL.text)
    bar(x + icoS + 9, ty + valH + 3, satBarW, 5, HUD.sat, satCol)
    x = x + satW + gap
    fillBox(x, 12, 1, panelH - 24, COL.divider)
    x = x + 1 + gap

    local cy = (panelH - chipS) / 2
    chip(x, cy, chipS, "bone", p.hasFracture, COL.fracture, p.hasFracture and pulse(5, 0.7) or 1)
    chip(x + chipS + chipGap, cy, chipS, "virus", p.hasDisease, COL.disease, p.hasDisease and pulse(5, 0.7) or 1)
end

-- ----------------------------------------------------------------------------
-- Vehicle panel
-- ----------------------------------------------------------------------------

function readVehicleState()
    local car = getPlayerCar()
    if not car then return nil end

    local sampId = getCurrentSampVehicleId()
    local d = sampId and ensureVehicleData(sampId) or nil
    local lv = launcherData.vehicle

    return {
        key        = sampId or car,
        fuel       = pick(d and d.fuel, lv.fuel),
        locked     = getCarDoorLockStatus(car) ~= 0,
        speedLimit = pick(d and d.speedLimit, lv.speedLimit),
        speed      = math.floor(getCarSpeed(car) * CFG.speedMultiplier + 0.5),
        hp         = getCarHealth(car),
        engine     = isCarEngineOn(car),
    }
end

function drawVehicleRow(x, y, w, iconName, label, valueStr, frac, color, alertGlow)
    local fv, fl = HUD.fonts.val, HUD.fonts.lbl
    local valH, lblH = fontH(fv), fontH(fl)
    local icoS = 20
    local tx = x + icoS + 8
    local tw_ = w - icoS - 8

    icon(iconName, x, y + (valH + 10 - icoS) / 2, icoS, mulAlpha(color, alertGlow))
    text(fl, label, tx, y + (valH - lblH) / 2 + 1, COL.dim)
    text(fv, valueStr, tx + tw_, y, COL.text, "r")
    bar(tx, y + valH + 4, tw_, 6, frac, color)
end

function drawVehiclePanel(sw, sh, dt, st)
    local ff, fv, fl = HUD.fonts.speed, HUD.fonts.val, HUD.fonts.lbl
    local speedH, valH, lblH = fontH(ff), fontH(fv), fontH(fl)

    local pad, cs, cg = 14, 26, 6
    local chipsW = cs * 3 + cg * 2
    local numW, kmhW = textW(ff, "888"), textW(fl, "KM/H")
    local leftW = math.max(chipsW, numW + 5 + kmhW)
    local rowH, rowGap = valH + 4 + 6, 10
    local rightW = 128
    local speedTop = 5
    local leftH = speedTop + speedH * 0.86 + 8 + cs
    local rightH = rowH * 2 + rowGap
    local panelH = math.floor(math.max(leftH, rightH) + pad * 2 - 4 + 0.5)
    local dx = pad + leftW + 16
    local panelW = dx + 1 + 16 + rightW + pad

    HUD.ox, HUD.oy = placePanel(CFG.vehicle, panelW, panelH, sw, sh)
    HUD.oy = HUD.oy + math.floor((1 - HUD.vis) * 14 * HUD.S + 0.5)
    panelBackground(panelW, panelH)

    local fuelFrac = st.fuel ~= nil and clamp(st.fuel / CFG.fuelMax, 0, 1) or 0
    local hpFrac   = clamp((st.hp - CFG.hpMin) / (CFG.hpMax - CFG.hpMin), 0, 1)
    if HUD.vehKey ~= st.key then
        HUD.vehKey = st.key
        HUD.fuel, HUD.hp = fuelFrac, hpFrac
    end
    local k = 1 - math.exp(-dt * 8)
    HUD.fuel = HUD.fuel + (fuelFrac - HUD.fuel) * k
    HUD.hp   = HUD.hp   + (hpFrac   - HUD.hp)   * k

    local sy = speedTop + 4
    text(ff, tostring(st.speed), pad, sy, COL.text)
    text(fl, "KM/H", pad + numW + 5, sy + speedH * 0.79 - lblH * 0.79, COL.dim)

    local cy = panelH - pad - cs + 2
    chip(pad,                 cy, cs, "engine", st.engine == true, COL.engine)
    chip(pad + (cs + cg),     cy, cs, st.locked == true and "lock" or "unlock", st.locked == true, COL.locked)
    chip(pad + (cs + cg) * 2, cy, cs, "gauge", st.speedLimit == true, COL.limiter)

    fillBox(dx, 14, 1, panelH - 28, COL.divider)

    local rx = dx + 1 + 16
    local top = (panelH - rightH) / 2

    local fuelCol = st.fuel ~= nil and levelColor(HUD.fuel) or COL.off
    local fuelGlow = (st.fuel ~= nil and st.fuel <= CFG.fuelBlink) and pulse(7, 0.2) or 1
    drawVehicleRow(rx, top, rightW, "fuel", "FUEL", st.fuel ~= nil and (tostring(st.fuel) .. " L") or "--", HUD.fuel, fuelCol, fuelGlow)

    local hpCol = levelColor(HUD.hp)
    local hpGlow = st.hp <= CFG.hpMin and pulse(7, 0.2) or 1
    drawVehicleRow(rx, top + rowH + rowGap, rightW, "wrench", "HP", tostring(math.floor(st.hp + 0.5)), HUD.hp, hpCol, hpGlow)
end

-- ----------------------------------------------------------------------------
-- Main loop HUD
-- ----------------------------------------------------------------------------

function drawHud()
    local sw, sh = getScreenResolution()
    local S = math.max(sh / 1080, CFG.minScale)
    if HUD.sh ~= sh or HUD.scale ~= S then
        HUD.sh, HUD.scale = sh, S
        buildFonts(S)
    end
    HUD.S = S

    local now = os.clock()
    local dt = clamp(now - (HUD.lastClock or now), 0, 0.1)
    HUD.lastClock = now

    if not sampIsLocalPlayerSpawned() or (CFG.hideWhenPaused and isGamePaused()) then return end

    HUD.alpha = 1
    drawPlayerPanel(sw, sh, dt)

    local st = isCharInAnyCar(PLAYER_PED) and readVehicleState() or nil
    if st then HUD.veh = st end
    HUD.vis = clamp(HUD.vis + (st and dt or -dt) * 6, 0, 1)
    if HUD.vis > 0.01 and HUD.veh then
        HUD.alpha = HUD.vis
        drawVehiclePanel(sw, sh, dt, HUD.veh)
        HUD.alpha = 1
    end
end

function hudThread()
    while not sampIsLocalPlayerSpawned() do wait(100) end
    loadTextures()
    while true do
        wait(0)
        local ok, err = pcall(drawHud)
        if not ok and err ~= HUD.lastError then
            HUD.lastError = err
            print("srp_launcher HUD error: " .. tostring(err))
        end
    end
end

function hudCleanup()
    releaseFonts()
    for name, t in pairs(HUD.tex) do
        pcall(renderReleaseTexture, t)
        HUD.tex[name] = nil
    end
end

-- ============================================================================
-- Addresses / offsets (GTA SA 1.0 US)
-- ============================================================================

local ADDR = {
    HANDLING_MGR   = 0xC2B9C8,
    CONVERT_DATA   = 0x6F5080,
    SETUP_SUSP_CAR = 0x6A65D0,
}
local HANDLING_SIZE = 0xE0

local VEH = {
    HANDLING_PTR = 0x384,
    RT_FLAGS     = 0x38C,
    CUR_GEAR     = 0x4B4,
    GEAR_CHANGE  = 0x4B8,
    MASS         = 0x8C,
    TURN_MASS    = 0x90,
    AIR_RES      = 0x98,
    BUOYANCY     = 0xA0,
    COM          = 0xA4,
}

local H = {
    MASS              = 0x04,
    TURN_MASS         = 0x0C,
    DRAG_MULT         = 0x10,
    COM_X             = 0x14,
    COM_Y             = 0x18,
    COM_Z             = 0x1C,
    PERCENT_SUBMERGED = 0x20,
    BUOYANCY          = 0x24,
    TRACTION_MULT     = 0x28,
    DRIVE_TYPE        = 0x74,
    ENGINE_TYPE       = 0x75,
    NUM_GEARS         = 0x76,
    TRANS_FLAGS       = 0x78,
    ENGINE_ACCEL      = 0x7C,
    ENGINE_INERTIA    = 0x80,
    MAX_VELOCITY      = 0x84,
    BRAKE_DECEL       = 0x94,
    BRAKE_BIAS        = 0x98,
    HAS_ABS           = 0x9C,
    STEERING_LOCK     = 0xA0,
    TRACTION_LOSS     = 0xA4,
    TRACTION_BIAS     = 0xA8,
    SUSP_FORCE        = 0xAC,
    SUSP_DAMPING      = 0xB0,
    SUSP_HIGH_DAMP    = 0xB4,
    SUSP_UPPER        = 0xB8,
    SUSP_LOWER        = 0xBC,
    SUSP_BIAS         = 0xC0,
    SUSP_ANTIDIVE     = 0xC4,
    COLLISION_DAMAGE  = 0xC8,
    MODEL_FLAGS       = 0xCC,
    HANDLING_FLAGS    = 0xD0,
    SEAT_OFFSET       = 0xD4,
    MONETARY_VALUE    = 0xD8,
    FRONT_LIGHTS      = 0xDC,
    REAR_LIGHTS       = 0xDD,
    ANIM_GROUP        = 0xDE,
}

local driveTypes  = {front = 'F', rear = 'R', full = '4'}
local engineTypes = {petrol = 'P', diesel = 'D', electric = 'E'}

-- ============================================================================
-- Memory access
-- ============================================================================

function rf(a)      return ffi.cast('float*', a)[0] end
function wf(a, v)   ffi.cast('float*', a)[0] = v end
function r8(a)      return ffi.cast('uint8_t*', a)[0] end
function w8(a, v)   ffi.cast('uint8_t*', a)[0] = v end
function ri32(a)    return ffi.cast('int32_t*', a)[0] end
function wi32(a, v) ffi.cast('int32_t*', a)[0] = v end
function ru32(a)    return ffi.cast('uint32_t*', a)[0] end
function wu32(a, v) ffi.cast('uint32_t*', a)[0] = v end

-- ============================================================================
-- Custom handling record
-- ============================================================================

local customBuf = ffi.new('uint8_t[?]', HANDLING_SIZE)
local CUSTOM    = tonumber(ffi.cast('uintptr_t', customBuf))

local driveIdCache = {}

function findDriveId(stock, driveByte)
    local cached = driveIdCache[driveByte]
    if cached then return cached end
    local stockId = ri32(stock)
    local base = stock - stockId * HANDLING_SIZE
    for i = 0, 209 do
        if r8(base + i * HANDLING_SIZE + H.DRIVE_TYPE) == driveByte then
            driveIdCache[driveByte] = i
            return i
        end
    end
    return stockId
end

function build(d, stock)
    local tc, tr, br, su, com = d.traction, d.transmission, d.brake, d.suspension, d.com
    local drive, engine = driveTypes[tr[5]], engineTypes[tr[6]]
    if not drive or not engine then return false end
    if not (d.mass and d.mass > 0) then return false end

    local c = CUSTOM
    ffi.copy(customBuf, ffi.cast('void*', stock), HANDLING_SIZE)

    wf(c + H.MASS, d.mass)
    wf(c + H.TURN_MASS, d.turnMass)
    wf(c + H.DRAG_MULT, d.drag)
    wf(c + H.COM_X, com[1]); wf(c + H.COM_Y, com[2]); wf(c + H.COM_Z, com[3])
    w8(c + H.PERCENT_SUBMERGED, d.submerged)
    wf(c + H.TRACTION_MULT, tc[1])
    wf(c + H.TRACTION_LOSS, tc[2])
    wf(c + H.TRACTION_BIAS, tc[3])
    w8(c + H.NUM_GEARS, tr[1])
    wf(c + H.MAX_VELOCITY, tr[2])
    wf(c + H.ENGINE_ACCEL, tr[3] * 0.4)
    wf(c + H.ENGINE_INERTIA, tr[4])
    w8(c + H.DRIVE_TYPE, drive:byte())
    w8(c + H.ENGINE_TYPE, engine:byte())
    wf(c + H.BRAKE_DECEL, br[1])
    wf(c + H.BRAKE_BIAS, br[2])
    w8(c + H.HAS_ABS, br[3] and 1 or 0)
    wf(c + H.STEERING_LOCK, d.steering)
    wf(c + H.SUSP_FORCE, su[1])
    wf(c + H.SUSP_DAMPING, su[2])
    wf(c + H.SUSP_HIGH_DAMP, su[3])
    wf(c + H.SUSP_UPPER, su[4])
    wf(c + H.SUSP_LOWER, su[5])
    wf(c + H.SUSP_BIAS, su[6])
    wf(c + H.SUSP_ANTIDIVE, su[7])
    wf(c + H.SEAT_OFFSET, d.seat)
    wf(c + H.COLLISION_DAMAGE, d.damage)
    wu32(c + H.MONETARY_VALUE, d.cost)
    wu32(c + H.MODEL_FLAGS, d.modelFlags)
    wu32(c + H.HANDLING_FLAGS, d.handlingFlags)
    wu32(c + H.TRANS_FLAGS, d.handlingFlags)
    w8(c + H.FRONT_LIGHTS, d.lights[1])
    w8(c + H.REAR_LIGHTS, d.lights[2])
    w8(c + H.ANIM_GROUP, d.animation)

    callMethod(ADDR.CONVERT_DATA, ADDR.HANDLING_MGR, 1, 0, c)

    if d.type ~= "bike" then
        wi32(c + 0x00, findDriveId(stock, drive:byte()))
    end

    local mv, acc = rf(c + H.MAX_VELOCITY), rf(c + H.ENGINE_ACCEL)
    return mv > 0 and mv < 100 and acc > 0 and acc < math.huge
end

-- ============================================================================
-- Swap / restore
-- ============================================================================

function refreshCache(carPtr, h, isAuto, airRes)
    wf(carPtr + VEH.MASS, rf(h + H.MASS))
    wf(carPtr + VEH.TURN_MASS, rf(h + H.TURN_MASS))
    wf(carPtr + VEH.AIR_RES, airRes)
    wf(carPtr + VEH.BUOYANCY, rf(h + H.BUOYANCY))
    wf(carPtr + VEH.COM,     rf(h + H.COM_X))
    wf(carPtr + VEH.COM + 4, rf(h + H.COM_Y))
    wf(carPtr + VEH.COM + 8, rf(h + H.COM_Z))

    if isAuto then callMethod(ADDR.SETUP_SUSP_CAR, carPtr, 0, 0) end

    local maxGear = r8(h + H.NUM_GEARS)
    if r8(carPtr + VEH.CUR_GEAR) > maxGear then
        w8(carPtr + VEH.CUR_GEAR, maxGear)
        wf(carPtr + VEH.GEAR_CHANGE, 0.0)
    end
end

function syncFlags(carPtr, from, to)
    local diff = bit.bxor(from, to)
    if diff == 0 then return end
    local cur = ri32(carPtr + VEH.RT_FLAGS)
    wi32(carPtr + VEH.RT_FLAGS, bit.bor(bit.band(cur, bit.bnot(diff)), bit.band(to, diff)))
end

local active = nil

function apply(car, d)
    local carPtr = getCarPointer(car)
    if carPtr == 0 then return false end

    local stock = ru32(carPtr + VEH.HANDLING_PTR)
    if stock == 0 or stock == CUSTOM then return false end
    if not build(d, stock) then return false end

    local stockDrag, stockAir = rf(stock + H.DRAG_MULT), rf(carPtr + VEH.AIR_RES)
    local customDrag = rf(CUSTOM + H.DRAG_MULT)
    local airRes = stockDrag > 0 and customDrag * (stockAir / stockDrag) or stockAir

    active = {
        car = car,
        stock = stock,
        stockAir = stockAir,
        stockFlags = ru32(stock + H.HANDLING_FLAGS),
        customFlags = ru32(CUSTOM + H.HANDLING_FLAGS),
        isAuto = not (isCharInAnyBoat(PLAYER_PED) or isCharInAnyHeli(PLAYER_PED) or isCharInAnyPlane(PLAYER_PED) or isCharOnAnyBike(PLAYER_PED)),
    }
    wu32(carPtr + VEH.HANDLING_PTR, CUSTOM)
    syncFlags(carPtr, active.stockFlags, active.customFlags)
    refreshCache(carPtr, CUSTOM, active.isAuto, airRes)
    return true
end

function restore()
    local st = active
    active = nil
    if not st or not doesVehicleExist(st.car) then return end
    local carPtr = getCarPointer(st.car)
    if carPtr == 0 then return end

    wu32(carPtr + VEH.HANDLING_PTR, st.stock)
    syncFlags(carPtr, st.customFlags, st.stockFlags)
    refreshCache(carPtr, st.stock, st.isAuto, st.stockAir)
end

function tryApply(car)
    local ok, sampId = sampGetVehicleIdByCarHandle(car)
    local d = ok and vehicles[launcherType[sampId]]
    if not d then return true end
    return apply(car, d)
end

-- ============================================================================
-- Main
-- ============================================================================

function main()
    while not isSampfuncsLoaded() or not isSampLoaded() do wait(100) end
    while not isSampAvailable() or not isOpcodesAvailable() do wait(100) end

    repeat wait(0) until sampGetCurrentServerName() ~= "SA-MP"
    local serverName = sampGetCurrentServerName()
    if not (serverName:find("Samp%-Rp%.Ru") or serverName:find("SRP")) then
        thisScript():unload()
        return
    end

    lua_thread.create(hudThread)

    local failedCar, lastCar = nil, nil

    while true do
        wait(0)

        local car = isCharInAnyCar(PLAYER_PED) and getPlayerCar() or nil

        if active and active.car ~= car then pcall(restore) end

        if car ~= lastCar then
            resetCurrentVehicleState()
            if car then
                HUD.vehKey = nil
                HUD.vis = 0
            else
                failedCar = nil
            end
        end

        if car and not active and car ~= failedCar then
            local ok, res = pcall(tryApply, car)
            if not ok or res == false then
                failedCar = car
                if active then pcall(restore) end
            end
        end

        lastCar = car
    end
end

function onScriptTerminate(script, quitGame)
    if script ~= thisScript() or quitGame then return end
    pcall(restore)
    pcall(hudCleanup)
    for _, t in pairs(launcherTexts) do pcall(sampDestroy3dText, t) end
end

-- ============================================================================
-- HUD icons (PNG, base64)
-- ============================================================================
HUD_ICON_B64.corner_bl = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABk0lEQVR42sWXLUsEURSGnzuzCzZZwTXahPWjiEWwGCwGswgi2NS/4G9QsAs2LXabBovFpAiaTCbFYJHdmdfguXAZZF3X3XsPXObMhLnPfc/XjJMkEloGlKkBXs1XKoD31Ao8m1+mArhLrcCt+S4VwA3wab5SADwBD6kqwZ/6MlUiZnY9r9xHMyfJ2cb3wJQpksVUIAcK4NgqoUyhAMAY8Ag0YpalT8LcZsKRbVzEVCA8baOiQharCnzivQH7Mce0C75HXBCSa2DRQpHHAgg/UFo2I+r2zA07BASdMLfWvGN+J0YOhFYANeAEODQV2rFCEOaDP/0psG4Q9VgAHsLH/gJYGQZEtzpXMJ5XgTPbvDPIsf1bo/EQBbABHFh+DK5bSuplOUmZ+duSPvRtbUml/mH8YTlJNfPnJF0F7+kbhD5WLQDak/RSASn+AuD6/DXMgvxoArvWuJpB7hRBF3X9lGEvlgfJOAFsAZvA7A8dVhUYNwiAatPy6iwBa8AyMA2MDEuBbiDeWsACMA/MAJPAKDAOZF8L975U4sKYDQAAAABJRU5ErkJggg=="
HUD_ICON_B64.corner_br = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABlElEQVR42sWWsS5EQRSGvzv3ehWNUKg9gHgDap3EE3gGEgUVIRqNRqugkGhkq0VCtZUgaykkZN37a84kk2tZu3ZnTjKZuTe59//Pf2b+OZkkkTAcaaNKRcCr3k6twEsqApXNrdQKNFMRyGxuZAmOoYzABzDjEp6AG+DOJdyAp4BcQvM7Aoi9Byqr/y0wlcIJPYEdoATymAp4nA4wCTzHvoxKy34TaAM5oFgKVLXsO14VF7H2Dlgz6Z0vSQwFSpP7ApizMlSxCMjAusCsuZ8LSkIx5uw/gQlg2cBzUyRKS9Y18A1gz5Itv12LYyqBBz8EFgNwxSDgwU+A+WAvaNxdsYKaHwIL/cBHScC7XAGsA0uB5L8qXIwg69L+8wasAruB0fQvr4aLSlI3eD6TNC0JSYWkzNZ9x6AEyhrwvaSVALD4K7Af/U6BAjfLg272EdgGtmydBRY7WHscEFANNOuxSZvAAbAPPNi7vJfBDEOgV7wD19ZAHgPnQZY/mssgUQTX5RPwCrSAK6ABXJqH178p7cz/O74A/b955YnUN8gAAAAASUVORK5CYII="
HUD_ICON_B64.corner_tl = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABpklEQVR42sWXPU7DQBCFv10bgUTBn4CSClAgNBESIKWhoKWhoUGgFEiAOArcIKJAXIGaE9DRcAEuQBecoZkVK0OCHdu7T7K8suy8N2+eJ2sjItQEAyTAV+56C9gFOsA2sAbMAcuANTUIyBNboAscA4fAFjAz8uGKAhIg0/UqcA6cAe3cfUNAVKzxhE8swOoPCrACXANXukavZ3qfT/obIlL2SPVsRORGRD7kBwMRyaQEyhAbj3xHRF5yxEOZAGXIra57IvJZldjBFky56+sd0Admtcfp2P4WQFqA3GiYHoFTfd0SPSojLUAO8AwcAQNgihph/xkuQ+CpKfJxAtxku1fbGyEfNYjcdLsAHpok/0uAVdtbwKsS26pJL9oCP/F97w+kMfK8AKvWXwIH3uvWKFwLXJULwLuex4W0dgcSnXS3wJLmoHFy54CrfjFXvQkhwHrV91REForcd8ACb8CGirGhBLidzT6wGZrcD+GJt3cjtACju1dCV+8I13X0EjJ8voA9YFrtjyKg4225iCGgTURY/VaLEkBHOh/TASMiWazqnQM2pgPf94mlrxf1FVQAAAAASUVORK5CYII="
HUD_ICON_B64.corner_tr = "iVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAABqElEQVR42sXWPYvVQBTG8d9k76JgI/oB7LTwpdhGLS0EexsbC7fYRvwoWmolKCJY21poYSlWvoCdlaigCBbK3ZtjMwOz1yh72ZvJA2GSEJI/z3nOyaSICPT4ih/4iLd4jVd4b69mWCCsQSkD/Eu/8A7P8RQvM+zaQGqAeg0kdEvPv8EjPMTnfG8jg4ziQIHp84dSvv8F93A3n6d89CsTxGpaRMS8uv4UETcjIkWEiJjldd/HqgBF/RLIi4g4W0GksQGGQH5GxHZ+cbdfiO6gXVR1wxHcx+0q0OmgIVwpThlkhie4nkMZ/2vVdQIUzbGJZ7iy1E1/qbN+bWaIy3g80MKjA9QQ13AHuxmiSQmGynEDD4am5tgAZYrOsZV/bF09MTvjqtT9cG7RrhrbTQDKz2oXF7GTS9C1KkFRsfw7TuYVooUDqrofx62cjY2WDtT7jeLCt1YZqAO5wDFsFxdaOlCykPABp9G3dKA4HjiFCy1DONQRV1tnYHn2XEJqnQHVjvs3zk3hQNk9H8L5KQDqmbA1FUDRmakAyndPTO3A0Sm6YM9MmNqB7g9JC92BTh0L8gAAAABJRU5ErkJggg=="
HUD_ICON_B64.icon_bone = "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"
HUD_ICON_B64.icon_coin = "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"
HUD_ICON_B64.icon_engine = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEk0lEQVR42u2bTcgVVRjHf2fmvi6C1w9aiCJqCGq1il4VFyUtaisY7aUPqHatpEWrFr0tUwRFW7QUFArc+AFCESpFiyDUSMtFBAkV2pf33pmnxfsceDzMjPdjztzJOwcOZ+7c+84553+ej//zPPM6EWGeW8Kctw6ADoAOgA6ADoAOgDluvQjPdJHXLG0GIAHyBqS2tjlcjVTYmdNZG2nzfxTM1QoJ8KfyIvAhsDWCKgjwE3AIuFCXJNQhAYkubhPwHbAYWQXuAk8DPyvI+ay9gAdgl25+oJ9j9AGwGljSz0kbVMCfwA86Lui9pECEsxGfmRaoUK7PBrgVzD1TCfCb/RZYrniuU8BH6a5irR/oXK2xAaEXeBI4BjxvTjwFPgfe1+us4uQz4L2Sv38TuFanF0jaSlAaI1wiUkdPdFyW+O2wmdNNu/Y6VMCL7RLwlbHYdRtB+9yTwBvGA0kbqPAmHYf6XCnZ2KQq5QEZAK/rtQehyCZIU0bQL2w9cB1YE0nnrWv1IHtJqOIn0oQXiEWF/ck+BqyqAOFd/c67xQy4F1sCnFlMHojd2pot/UbgDLBDN5cGUnE34AR94AvgbeDXKs5QBYCr0CVXoqMuYji8BThXAUJR+xQ4ULWuIgDCjYTo+c0vAC/ovUtqnPx3LkIOIFMQzgPbjQpQYgBFw+etwJ+l5KnCR642186MTkQ2ishV45uviMgG8z0ReqrjFhG5ofMOtQ9EJDPryXX8XUTWBXt4oCcFrHA9cBr4HvhGDZv3v6levwXsVl3rA3uUpsqYrm6c5sX+NvAScFU/pyoJySQMtVcg/seB/QaMM8BTJv4G2BnoXq4xQOyW6Zy3geeAfcDjOv9e4B3zm7GIkNf5RROEOB0X9YQ/U1ckBbahyeyyB34AXDT3/1IAZBom6CloaoyZAP+o0Rnq7+7POJudGze8oOtajEGFPc08CDyrEtAHnmkwC1xFlb2kDiddR2/EcPkV7bNIg9OGwkgebDRtoADSuspQMs+lsWRea4PeE9wCfjPJj23AuhmkwWi6OuwzOIdYyfvv1fFi8P0jA4ArkYJHVgXCjf2tkVNuKjwOuNNg+XucXEFqagnJNAD4IOY+cFTvr1KW9SVw2VBjacnBeSL0rxKhe0xpBD29XAZ+0SjwJvCRTuJGOBHX0OZ9mSwMhsaW0F5J2PiJ9nGyrP0G7EVqEiOnNEgr+o1M6wXSh9TpisRxD7BZgUgjb/6czpdpr4oF3CQAZCb6k5LTzgMAtunCNpvkhauph5vfoWtLTXdBKT1TQ96vk+F5MM4GeXefs9sZgFDXewFZQVK0F9gu23326pLmCZIytZgkLe6N0AlWKjQDU7f3J38deFmN6TSF0zrS4nfGzQozorXPWSlKvBZkaP2i+sor3JQATFIYyRWUaIURC8LHwKslILS+NNab8l2ARCUABWFgWJlEIj9DVTlbIS5Ss7yJ4miRJOQRs0QJNZfH6yhYOPOCxJF5fEEirBUuAU9EkoAfga8fUrec2UtS/8t3hXuRLHUSsR5QK8Cu+79Buv8Y6QDoAOgA6ADoAJjX9h9F8xPtj5pcxwAAAABJRU5ErkJggg=="
HUD_ICON_B64.icon_food = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFT0lEQVR42u2bTYgcRRTHf93T7kYiuzDRXBIFiYheAibmEBVBNupBT148iCgiHtSDGvTgQQkeFBeR4BeIxxzEg/gVwYO6EowEPxMVRPAQDCtmEYwx7OzO9DwP+yp5Vqp7enZmd7o7U1BMbdebmnr/fvU+tyIRIaNFQKzjLpBJqHSx0qTkt4au3dU+7BZ5XfL2H2UAEAW+EGUsEnuMRDlg+XPxkECIFNg8UIP7CgHgCC8CbtFnnwPtwCLu763ALuB34Jsem70euBz4GjjRA7AijMee1F2s618BTAGngbmM/YOI2B5pv1REDsu59qU+c/OISEM/7xCRBUP7klnLrRvr5wuG7qSIzHhr9dPtdzaLyEMi8oGIHBeRJfl/Oywim7z9IyLnAZDo53P6xSWz2D5D4xZKROQnnW+JSFfHO8wm3UZ36lxXaUVEfvTW65f5KRF5RkTm5fyWikgnY/9n10oyROsaPUtWCV7r0QhwCbBFxxMqig1gG/Cdipxr24ySnNDxFmAjcMqj7aVEU2AGeB24Wp+nnhKMzT5D+z+rhEJNvLm4wFkMjf01owxtTZ/MPwJ8osx3dG1rXYry2ZOxMrVEmX8SeFWZTfW5G8fm70KtKgA09E0/ALyoY2f6xEjAPDALHDFHt/IAOLHfrmfe6SYn7u4YzQI7gKeA34oCkFQAAPd23wAmjaJ1QCyoZHxkeJro51xV4e3fDdxgmHcK9RRwK3BUHTfU4ZE66AAn4g0Va/GkAuA+w3x7NR5lmQFwwdVOPdtWImLgXeB9leL2ID9SZgkAuM04Os4/WQaeHTCOKD0AjrFd3pGIgG+Bnz0PsFYAWMfmykA4e8T4AdRVAlxouyngYp8YVPSrAkCiIPjtj2FqWkquCEN+/fKFAkCR6POCBIAqAhBVHQAZALBojVLgQ9GyoXYm8OYuM755YqK0LGATs34H2BygWxzEjV1LCZg3dtZFX7s1Imtr7wB/Zdjj0zrf0r4BeNDz8QFOKgilkQC3sTngae/cbgA+BPYDvyjtRi/2dvR7dC5WR+Z+4DpzjDr6+ZVKVaLPRg6A87XngGOahUmNqDeBfT2qMwCPaw8lRW1y9M2imZv1OgLuDbWBJzxg3HzH9KxApOvRdQ3zbQXqFeD7IZbHhqYD3Bv/FHhMx7FhJNZnjRwdEhmahlGErn7wMbDX6JfSKUEHwn7gXuBPPS4Nk5DMy+n7FVpnFWLgNeAuA6iU0QxiwtEDwGfAPcDtrFR4pg1zUwEgzhjztshK0fQQ8DbniqfRqJkvkhTtevn2WY3OJnV+mpWc3LQpeyXAo8B7Om4B/wZSXSNnvmhWOPXq74vGdncyGPkH+DvwW92yeYRJH25wxzvfYlLRoXUjY99lADsvaxnHxKvckPQQ4yI0RVpLvUofiO3GIiWBXvnaoHOWWqpAbf1PgIfVLV/2/I2Wfi7VoTLkCqIHgRs9T7Kp3uoXqmvEsyy7vTpCJQFwG39LnaamEXunf/YMmoOIK1AUXVCRj4ypteNOoEtdUmLOI31HY5OGMcfpMHyJKuQEHQgvA3cCP+Ro/76tQBX+P8CCcFADqZuAm4GrNO9AQAluLSIhVQHAgpBqXHEoh/aAxi5pnQCwbnmcIebO85ys2xHwrUPem62VFahVYWQMwBiAMQBjAMYAjAEYAzAGYAzAGIAaARBKfUtJeOtmjIcGQMRKyeu4jpfNxaVfR1z3P2bK7q7kfzT8Cvu/sOjf3ZvxLk4+712WXM/u7h82Axc/m6H7iVHO5emiUhC6OjvKym8/V38HBqDfy9PrDQKruTy9WhCKXp9fTxB6Xv//D0ZW1HvicBO7AAAAAElFTkSuQmCC"
HUD_ICON_B64.icon_fuel = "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"
HUD_ICON_B64.icon_gauge = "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"
HUD_ICON_B64.icon_lock = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFGElEQVR42u2bTYgcRRTHf9Uz2Y2oMaK7RPzARDE3E5EsePYjB+M3+HUSRdB40EsQPejV6EUE9WIQcoiCRgh6EQ+eclAT9RJRwSgmsLpuSJZBspmd6eehX+Gj7Jnpmame7cEuKHqmu/rVe/969fX+1U5EmHByQQaQIE8sNSdodANINfczMtHcnQQYrmQPcMYYny4CrgWuAy7Vey3gd+AUcD5ooFKBKBOAhjF8HrgfuBvYCWwBZoLybeAP4HvgM+AIsJQjayoA8ApvAl4AngGuCsrYruA9xaZF4F3gTfWQUkAoAwCv6O3AO8BNer8bDIJ5yQ6CDb3+COwFviwFBBGJmRt6fU5EOpKlNRFJ9XdX/3flvyl8lup/UVnPBnVEyTGNb+p1nzGoYwzsBAa3RaSluR08C9/zAO4L6ho7x+oC3jWfBA4AHb3ngn5+GjgMfA78CpzVZ5cDW4HdwEPANcF7ovKbWsf70bpDRLe/WURWteW7xgt8el1E5grImxORN4KuIUbuqtYVpTvEACBRRY4G7usVXxKRPUFXaeh7TrOXYV17j4gsB7K87KNGxroC4FvgkUDBVPM5EdmhZTaosYNkOi2LiNwiIisKQBrU8XAMLxjHeN96DRE5rgra1k9F5D5j/LDy/TsP5HhBKiLHAi+aOAAe+QXT6raFPo4wYvt3D+d4mIjIrnG9IBlznQ9wl1noiK7o2sCrwSww0hitMl5RmYmZEWzdbtQKkjGVA9hllEj1ehw4EawAR0n+3RPAt0Edtm6ZNABOlUt0/iZo7a/MFjjGGsMBXwdeAXC92W26SXuA39pekeOGpyNvYUW3ymGaUx1Yjy7g9+t5CiyWsMNczBl/No4b1EkihbfI2dvHThd66O/WE4BBM0TVZZYGwNSkGoD/OwDNEQBzZkXW6FOuGSns3hzQWA0t40ycMY0NgA8+pMEK7UyP+b6lQZFOBAA6Rmbe+uBMgaj0yAC4wOAbgG3AZfrs4iC87cvfoc9iRG28jNtyZoMZ4AngbwVjBTgJ/BKsDmWUqLBd2j4OPA/sAGYr3q0vKLfwFnAox5ZCADiz1D0APBrE89OA8iIn5p8Sf8BOemyYpEeZD4Gn+JdtkiIAODPYfQLco/3QTdGs4QfDJvAp8KAZHGXQNOh3Vy+r8W0V1DA7sSpnMTNDW214yexe+3qAF7AF+Am4JBDsu8a5irb85mDL7JmmFrAd+DMcD5o5I25H4/ObDGqpXr8AXgR+mzSPX3CvsBV4DbjT6JzqrLUbOGhs7DsN7jTo+QjMKSUtWhXu+2dVxx+Aq02fF7XpYNF1wLxx91TLfaPGb4i0wClrZdsCjpGxS5aQnR9mITTTY7px63GMZYQg6lrOs9lhNkMy5P2qgVD4fr0drgGoAagBqAGoAagBqAGoAagBqAGoAagBqAGoAaAfFy9lcfTEjw1K0fMFvSJC7ZwXZ4OweJWN35gDRnsYAP4K2BYBFsiiqysVbv01stD4gjmz6JmjpWEA+C4gG1KyT14+ovph8f1kvEZqGC5Hds6QosTIlcDP2uLWC6aNGEmNvtuB5UHEiKeVlskIhv3ad2aMwMRUREV5wcScLZhRW5bz6Pp+5Chk5Oi9U06OHiEjS8gjR4vQ4+8Bj5VMfZdFoR8CnmZIerzXAYm9wK1miqlqWiU7rP028MGoByRCT/CFtgE3khGnroKEyArZ8ZiTPfQf+cPJRoGPnqs2JSZFzicN+9lcUvGVoAx7TO4fhI7oFGcT7FoAAAAASUVORK5CYII="
HUD_ICON_B64.icon_unlock = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFCklEQVR42u2bTYgdRRDHfzPvZXejohFkicSDJoacxIVgrlFRg0I8qCzqTUQFDxEvEXMVMbmJEPCgF8UYUCLiRRBEErxoNF4MqNkgCIKaD9cVjbvvzT+Hqcai8+Z97cy+WTINw5s3011d9e/uquqqnkQSa1yS6AIITGTufk1Kew2FTu2+O0DI1OqvCRhJxTMgCN6NQN8C3A5cb8/+Ai4AZ4AlV7dVNRBVAtBygl8DPADMA3PArcDGHm1+BU4Bx4APHBipAVF+kVTF1bLfKUn7JZ3RlaUrqWNXt8f7BUn7JLUjmqVeVQgfGN4t6WQPgbuSsj5XACWUr4xWJSBUJfyzblRX3H03+u9Lx95lUd1A46kqQKhC+BejEZcbWV/+kXRR0lIPQDoOCH+/P+pr1VdZSjAovMdMeXWdOZOz9z8D7wFfAD8Bi8AMMAtsA+41RTnr/INAI7N+ngCORkp2okowtd/tNqLdaMpL0iVJr0jaNAS9zZJej5aCn1FLku6QlJSxHMoCIJF03E1Zz/gFSfdES6Xl2iV234qm9kMGqBwYQSeciMCfGAAtx6xnMDMAFiXttDobTNhBNBOri6S7JP3tLIQH+MEylGIZo9+S9GWk6ILimnfCj0o7tJkvoH3CzZ6JABA6noumaWD0o1UIH1uWDyPamc227atdCukq9Gdouzva5ATf/1W3qRlbRxuN15xlkd23zWp4XsYWYlzmAO52G5/A8PfANw6YcUto+y1wOupXDnwmAUBgbot7Fkb7c2OwVZKPIeBTA3cZ6Nj9TATKmgEQHJsp4MboGcBCifu1zGi/CZwzoWfs+eFJB0Q2FgBwvmQAUuCsLbd99v9d4Lj1250UAEnBNF8pedeeOd3yXNS/6hgSS6oIXdjIp+5/d73EBMucCaVGhlKu8nLVA9AeA7DEeWStPvXaE1hicrGDUgEIwYcscoLOF2jhJXNWOhMc3KECJu0htXkgtA3YCtxg7641Zyiuf5+9KydqM/zoL5q/sGD9JoM8xX4hMW9jnwReAO4Epmu+rP8DvgPeAI4M8heKAEicp/c28HiBKSpyhEo3VyPoKK/YjwJPA/8WzYReACRO2R0D9rrNR7qO/AXZEv8EeMQpRw0yg2E/f8CEXzZCLbfdrfMVrFPbeN8LvOziCX1nQCCwGfgBuC4iHJbGnzUd+U09wukyq7QD+C3WB+0epqMD7CHP3HZdYjIFPgNesvi+aiZ8AtwGHATudzxnZrX2AO84GfuawbnIqUiAX4BHo/R13cpF4/G0BWoyJ8ecATCUHzDrpntm9b424TdM2MEZ5NcsASeBW5wPkrhs01AATBWEwPy6qmMJa79XPGJ6lM2QRnxeNxCGft5shxsAGgAaABoAGgAaABoAGgAaABoAGgAaABoAGgDol99XRXl/KogNatgzC0URoeUeDaejsHidhZ/pAcbyKAD84RqGTPAu8ujqYo1Hf4U8NL4rOrMo4PdRADgVJRsy4Gbyo/B1D4sfIs9rZC7DlZCfNWTYxMhNwI824n4WrLfESOb43UF+zK5vYiSklc6RJxgO2dqZcgRT1xE1zQsG5d4x3g+aTFek6/slRyFPjj68zpOjH5MnS3p+mTpMevwt8s9UJp36Hic9fgR4hhHT40UHJJ4HdjoTU9dyifyg9mHg/XEPSMQzIVTayv+fvCY1TIgskh+POVvA/9ifzrYm8WV3yd8sl/LtcFpzT3DkY3KXAZiLdJI3tv90AAAAAElFTkSuQmCC"
HUD_ICON_B64.icon_virus = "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"
HUD_ICON_B64.icon_wrench = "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"