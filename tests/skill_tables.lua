-- The game's own numbers the cards of the skills are made of, as its files have them (version 4.2.0.0): the stamina table
-- whole, and of the vocations' parameters what the cards need. skill_numbers_test.lua makes a game of them.
--
--   Tables.stamina = { { { ID, Type, Value, Rate, MinValue }, ... }, ... }   one list a vocation; Type 0: Value is
--     taken, 1: Rate, a share of the maximum, at least MinValue (left out: 0). Two numbers stand there twice, as in the
--     game (4013, 5210)
--   Tables.jobs = { Job01Parameter = { ... }, ... }   app.JobParameter's own objects by their fields' names: a plain
--     table an object, array(...) and list(...) an array and a List of the game, curve(...) a via.AnimationCurve by the
--     points it goes through
--   Tables.shells = { [_ShellParamIdHash] = { ... }, ... }   the app.ShellParam of each of the four magicks
--   Tables.heal = { ... }   app.HumanActionParameter's HealAmountParam
local Tables = {}

Tables.stamina = {
    { { 1003, 0, -5, 1 }, { 1007, 0, -10, 1 }, { 1000, 0, -130, 1 }, { 1001, 0, -110, 1 }, { 1005, 0, -160, 1 },
        { 1009, 0, -140, 1 }, { 1002, 0, -80, 1 }, { 1010, 0, -140, 1 }, { 1011, 0, -140, 1 }, { 1012, 0, -140, 1 },
        { 1013, 0, -180, 1 }, { 1014, 0, -30, 1 }, { 1015, 0, -1, 1 }, { 1016, 0, -50, 1 }, { 1017, 0, -0.8, 1 },
        { 1018, 0, -0.7, 1 }, { 1019, 0, -480, 1 }, { 1020, 0, -0.6, 1 }, { 1021, 0, -140, 1 }, { 1022, 0, -0.4, 1 },
        { 1023, 0, -100, 1 }, { 1024, 0, -90, 1 }, { 1025, 0, -70, 1 }, { 1026, 0, -55, 1 }, { 1027, 0, -45, 1 },
        { 1028, 0, -40, 1 }, { 1029, 0, -120, 1 }, { 1030, 0, -80, 1 } },
    { { 2000, 0, -5, 1 }, { 2001, 0, -10, 1 }, { 2002, 0, -5, 1 }, { 2003, 0, -10, 1 }, { 2004, 0, -140, 1 },
        { 2005, 0, -140, 1 }, { 2006, 0, -180, 1 }, { 2007, 0, -60, 1 }, { 2008, 0, -0.7, 1 }, { 2009, 0, -20, 1 },
        { 2010, 0, -60, 1 }, { 2011, 0, -60, 1 }, { 2012, 0, -60, 1 }, { 2013, 0, -80, 1 }, { 2014, 0, -200, 1 },
        { 2015, 0, -80, 1 }, { 2016, 0, -0.5, 1 }, { 2017, 0, -24, 1 }, { 2018, 0, -200, -0.18 },
        { 2019, 1, -17, -0.18 } },
    { { 3001, 0, -1, 1 }, { 3000, 0, -130, 1 }, { 3002, 0, -150, 1 }, { 3003, 0, -35, 1 }, { 3004, 0, -150, 1 },
        { 3005, 0, -10, 1 }, { 3006, 0, -15, 1 }, { 3007, 0, -200, 1 }, { 3008, 0, -250, 1 }, { 3009, 0, -150, 1 },
        { 3010, 0, -250, 1 }, { 3011, 0, -250, 1 }, { 3012, 0, -250, 1 }, { 3013, 0, -300, 1 }, { 3014, 0, -400, 1 },
        { 3015, 0, -300, 1 }, { 3016, 0, -300, 1 }, { 3017, 0, -150, 1 } },
    { { 4000, 0, 0, 1 }, { 4001, 0, -3, 1 }, { 4002, 0, -15, 1 }, { 4003, 0, 0.25, 1 }, { 4004, 0, -4, 1 },
        { 4005, 0, 0.25, 1 }, { 4006, 0, 0.1, 1 }, { 4007, 0, 0.25, 1 }, { 4008, 0, 0.25, 1 }, { 4009, 0, 0.25, 1 },
        { 4010, 0, 0.25, 1 }, { 4011, 0, -100, 1 }, { 4012, 0, -200, 1 }, { 4013, 0, -125, 1 }, { 4014, 0, -150, 1 },
        { 4015, 0, 0, 1 }, { 4016, 0, -350, 1 }, { 4017, 0, -125, 1 }, { 4018, 0, -350, 1 }, { 4019, 0, -175, 1 },
        { 4020, 0, -75, 1 }, { 4021, 0, -1, 1 }, { 4022, 0, -25, 1 }, { 4111, 0, -50, 1 }, { 4112, 0, -125, 1 },
        { 4013, 0, -50, 1 }, { 4120, 0, -25, 1 }, { 4028, 0, -150, 1 }, { 4029, 0, -75, 1 },
        { 4030, 1, -125, -0.24 }, { 4031, 0, -150, -0.24 }, { 4032, 0, -250, -0.24 } },
    { { 5001, 0, -3, 1 }, { 5002, 0, -50, 1 }, { 5000, 0, 10, 1 }, { 5000, 0, 10, 1 }, { 5100, 0, -150, 1 },
        { 5110, 0, -100, 1 }, { 5120, 0, -160, 1 }, { 5130, 0, -160, 1 }, { 5140, 0, -120, 1 }, { 5150, 0, -60, 1 },
        { 5160, 0, -60, 1 }, { 5161, 0, -30, 1 }, { 5170, 0, -40, 1 }, { 5180, 0, -360, 1 }, { 5190, 0, -360, 1 },
        { 5200, 0, -125, 1 }, { 5210, 0, -50, 1 }, { 5210, 0, -100, 1 }, { 5220, 1, -150, -1, -800 },
        { 5111, 0, -1, 1 }, { 5112, 0, -1, 1 }, { 5113, 0, -15, 1 }, { 5131, 0, -160, 1 }, { 5164, 0, -50, 1 },
        { 5165, 0, -125, 1 }, { 5142, 0, -100, 1 }, { 5221, 1, -800, -1, -800 }, { 5222, 1, -800, -1, -800 },
        { 5300, 0, -100, -1, -800 }, { 5301, 0, -0.1, -1, -800 }, { 5302, 0, -0.1, -1, -800 }, { 5400, 0, -150, 1 } },
    { { 6000, 1, 500, -0.8, -700 }, { 6001, 0, -10, -0.8 }, { 6002, 0, -300, -0.8 }, { 6003, 0, -300, -0.8 },
        { 6004, 0, -250, -0.8 }, { 6005, 0, -300, -0.8 }, { 6006, 0, -400, -0.8 }, { 6007, 0, -450, -0.8 },
        { 6008, 1, -500, -0.8, -700 }, { 6009, 0, -200, -0.8, -700 }, { 6010, 0, -100, -0.8, -700 },
        { 6011, 0, -50, -0.8, -700 }, { 6012, 0, -200, -0.8, -700 }, { 6013, 0, -0.6, -0.8, -700 },
        { 6014, 0, -150, -0.8, -700 }, { 6015, 0, -70, -0.8, -700 }, { 6016, 0, -30, -0.8, -700 } },
    { { 7200, 0, -5, 1 }, { 7201, 0, -10, 1 }, { 7202, 0, -130, 1 }, { 7203, 0, -180, 1 }, { 7204, 0, -250, 1 },
        { 7205, 0, -80, 1 }, { 7206, 0, -300, -0.35 }, { 7207, 0, -110, 1 }, { 7208, 1, -125, -0.25 },
        { 7209, 1, -125, -0.15 }, { 7210, 0, -125, -0.33 }, { 7211, 0, -190, -0.33 }, { 7212, 1, -150, -0.09 },
        { 7213, 1, -150, -0.12 }, { 7214, 0, -220, -0.12 }, { 7215, 0, -300, -0.12 } },
    { { 8000, 0, -75, 1 }, { 8001, 0, -300, 1 }, { 8002, 0, -75, 1 }, { 8003, 0, -200, 1 }, { 8004, 0, -275, 1 },
        { 8005, 0, -150, 1 }, { 8006, 0, -225, 1 }, { 8007, 0, -150, 1 }, { 8008, 0, -200, 1 }, { 8009, 0, -150, 1 },
        { 8010, 0, -100, 1 }, { 8011, 0, -100, 1 }, { 8012, 0, -350, 1 }, { 8013, 0, 0, 1 }, { 8111, 0, -100, 1 },
        { 8115, 0, -1.5, 1 }, { 8501, 0, -300, 1 }, { 8502, 0, -75, 1 }, { 8503, 0, -275, 1 }, { 8014, 0, -375, 1 },
        { 8505, 0, -100, 1 }, { 8020, 0, -300, 1 }, { 8021, 0, -200, 1 }, { 8022, 0, -55, 1 }, { 8023, 0, -250, 1 } },
    { { 9000, 0, -5, 1 }, { 9001, 0, -10, 1 }, { 9002, 0, -200, 1 }, { 9003, 0, -200, 1 }, { 9004, 0, -0.5, 1 },
        { 9005, 0, -150, 1 }, { 9006, 0, -1.8, 1 }, { 9007, 0, -0.35, 1 }, { 9008, 0, -0.5, 1 },
        { 9009, 0, -0.35, 1 }, { 9010, 0, -300, 1 }, { 9011, 0, -250, 1 }, { 9012, 0, -200, 1 },
        { 9013, 0, -150, 1 }, { 9014, 0, -250, 1 } },
    { { 10000, 0, -50, 1 } },
}

local function array(...) return { array = { ... } } end
local function list(...) return { list = { ... } } end
local function curve(...) return { curve = { ... } } end

-- A BuffParameter: its time, the attack, the knockdown, the guard breaking and the damage taken, each in percent.
local function buff(time, attack, reaction, guard, defence)
    return { _Time = time, _AttackMultipleFactor = attack, _ReactionAttackMultipleFactor = reaction,
        _GuardAttackMultipleFactor = guard, _DefenceMultipleFactor = defence }
end
local function level(param) return { _Param = param } end
local function rally(time, damage, value, interval)
    return { _BuffParam = buff(time, damage, damage, damage, 33), _SlipDamageValue = value,
        _SlipDamageInterval = interval }
end

Tables.jobs = {
    Job01Parameter = {
        AscertainParam = { ConsumeStamina = -0.5, JustGuardConsumeStamina = -60,
            BuffParams = array(buff(1000, 100, 100, 100, 30), buff(1000, 100, 100, 100, 30)) },
    },
    Job02Parameter = {
        FullBlastParam = { Damage = curve({ 0, 0 }, { 300, 2 }, { 1000, 5 }, { 1650, 7 }, { 10000, 15 }) },
    },
    Job03Parameter = { AnodyneParam = { HealActionRate = 0.135, SecRecovery = 4 },
        SpellStockParam = { FactorStaminaPenalty = 1.75, FactorStaminaPenaltyLv2 = 1.5,
            FactorStaminaPenaltyLvEx = 1 } },
    Job04Parameter = {
        _PickpocketParam = { _Rate = 0.5 },
        _SnatchParam = {
            _Elements = array(level({ _HightRerityTableAddPer = 1, _HightRerityTableAddPer_LargeEM = 8 }),
                level({ _HightRerityTableAddPer = 2, _HightRerityTableAddPer_LargeEM = 16 })),
            _LevelExParam = { _HightRerityTableAddPer = 1, _HightRerityTableAddPer_LargeEM = 1 },
        },
        _AbsoluteAvoidanceParam = {
            _Elements = array(level({ _ConsumeStamina = -0.8 }), level({ _ConsumeStamina = -0.8 })) },
        _StealthParam = { _Elements = array(level({ _ConsumeStamina = -0.06 }), level({ _ConsumeStamina = -0.035 })) },
    },
    Job05Parameter = {
        HeavyRunningThrustParam = { StaminaConsumeRate = 0.65 },
        WarCryParam = { BuffParams = array(buff(15, 100, 100, 100, 100), buff(15, 100, 135, 135, 135)) },
    },
    Job06Parameter = {},
    Job07Parameter = {
        GungnirParam = { ConsumeStaminaOnFrame = 3,
            AttackRate = curve({ 0, 0 }, { 250, 3 }, { 1000, 4.5 }, { 10000, 10 }) },
        TwoSecondsParam = { HpDamageRate = 0.24 },
        BladeShootParam = { ConsumeStamina = 30, ConsumeStaminaLv2 = 20, ConsumeStaminaLvEx = 20 },
    },
    Job08Parameter = {
        SleepArrowParam = { ChargeArrowParam = { SecPrepare = 5.275, SecPrepareLv2 = 3.75 },
            SleepAmountCurve = curve({ 0, 1 }, { 0.8994, 10 }, { 0.9746, 20 }, { 1, 20 }) },
        LifeReturnParam = { BuffParams = array(buff(30, 100, 100, 100, 50)), ReviveNodamageFrame = 600 },
        SpiritArrowParam = { MaxHpDamageRateByFrame = 0.33, AttackValue = curve({ 0, 1 }, { 5, 1.5 }, { 97.5, 120 }) },
    },
    Job09Parameter = {
        _RageFregranceParam = { _Elements = array(level(rally(15, 200, 20, 2)), level(rally(23, 220, 20, 2.5))),
            _LevelExParam = rally(5, 0, 0, 1) },
        _HealingSmokeParam = { _Elements = array(level({ TargetLength = 20 }), level({ TargetLength = 25 })),
            _LevelExParam = { TargetLength = 25 }, RecoverDecoyHPRate = 0.3, ReduceHPRate = 0.15, InvincibleSec = 7.5 },
    },
    Job10Parameter = {},
}

local function shell(life, more)
    return { _ShellParameterBase = { ShellBaseParam = { LifeTime = life } }, _ShellAdditionalParameter = list(more) }
end

Tables.shells = {
    [3524349485] = shell(30, { _InterceptionNumber = 9 }),
    [3493273491] = shell(40, { _InterceptionNumber = 12 }),
    [2545705256] = shell(10, { _IgnitionTime = 13, _FinishTime = 6,
        _AttackMinDamages = array(0, 1500, 3500, 6000, 8500) }),
    [3639705881] = shell(10, { _IgnitionTime = 20, _FinishTime = 6,
        _AttackMinDamages = array(0, 1500, 3500, 6000, 8500, 12000, 16000, 21000) }),
}

Tables.heal = { FixedAmount = 125, FixedAmountRate = 0.1, CorrectionAmountRate = 0.0001, RealCorrectionAmountRate = 0.5 }

return Tables
