#property strict
#property script_show_inputs
#include <MomentumScalper/Types.mqh>
#include <MomentumScalper/SignalEngine.mqh>

int g_failures=0;
void Check(const bool condition,const string name)
  {
   if(condition) Print("PASS: ",name);
   else { Print("FAIL: ",name); g_failures++; }
  }

void OnStart()
  {
   Check(MathAbs(MSPipFromPoint(5,0.00001)-0.0001)<1e-12,"five-digit pip conversion");
   Check(MathAbs(MSPipFromPoint(3,0.001)-0.01)<1e-12,"three-digit pip conversion");
   Check(MathAbs(MSPipFromPoint(4,0.0001)-0.0001)<1e-12,"four-digit pip conversion");
   Check(MSFloorVolume(0.019,0.01,0.01,100.0)==0.01,"volume rounds down to step");
   Check(MSFloorVolume(0.009,0.01,0.01,100.0)==0.0,"minimum lot is not forced above risk budget");
   Check(MSFloorVolume(7.0,0.01,0.01,2.0)==2.0,"volume respects broker maximum");
   Check(MSFloorVolume(0.03,0.01,0.01,0.025)==0.02,"maximum volume remains aligned to broker step");
   double risk=0;
   Check(MSVolumeForRiskBudget(20.0,1000.0,0.01,0.01,100.0,risk)==0.02 && MathAbs(risk-20.0)<0.01,"risk budget sizing uses loss per lot and volume step");
   Check(MSVolumeForRiskBudget(5.0,1000.0,0.01,0.01,100.0,risk)==0.0,"risk sizing rejects budget below minimum volume");
   Check(MSDailyLossBreached(-100.0,100.0),"daily loss boundary triggers at limit");
   Check(!MSDailyLossBreached(-99.99,100.0),"daily loss stays unlocked below limit");
   Check(MSCooldownElapsed(100,130,30) && !MSCooldownElapsed(100,129,30),"cooldown boundary math");
   Check(MSPositionLimitReached(1,1) && !MSPositionLimitReached(0,1),"position limit math");
   Check(MSBrokerDayId(StringToTime("2026.10.27 23:59:59"))==20261027,"broker day identifier");
   Check(MSFreshQuote(97,100,3) && !MSFreshQuote(96,100,3),"quote freshness accepts exact age limit");
   Check(MSFreshQuote(102,100,3) && !MSFreshQuote(103,100,3),"quote freshness enforces future tolerance");
   Check(!MSFreshQuote(0,100,3) && !MSFreshQuote(1,0,3),"quote freshness rejects missing clocks");

   MSSignalEngine engine; MSSignal out; string why;
   Check(engine.Init(3,1.0,0.0001,0.0,0.0,0),"signal engine initializes");
   engine.AddTick(1.10000,1.10002,100,0,out,why);
   engine.AddTick(1.10005,1.10007,101,0,out,why);
   engine.AddTick(1.10020,1.10022,102,0,out,why);
   Check(out.direction==1 && MathAbs(out.momentum_pips-2.0)<0.02,"window momentum uses oldest of latest N ticks");
   engine.Consume(1);
   engine.AddTick(1.10020,1.10022,103,0,out,why);
   Check(out.direction==0 && why=="signal already consumed","signal latch suppresses repeated same episode");
   engine.AddTick(1.10000,1.10002,104,0,out,why);
   engine.AddTick(1.09980,1.09982,105,0,out,why);
   Check(out.direction==-1,"rolling buffer can produce opposite direction after turnover");

   Check(engine.Init(3,1.5,0.0001,8.0,5.0,0,120),"signal engine resets for replay");
   engine.AddTick(1.10000,1.10010,100,1.0,out,why);
   Check(engine.Count()==1,"spread at the ceiling is accepted");
   engine.AddTick(1.10005,1.10016,101,1.0,out,why);
   Check(engine.Count()==1 && out.direction==0 && why=="spread filter","wide quote does not enter the rolling window");
   engine.AddTick(1.10005,1.10015,102,1.0,out,why);
   engine.AddTick(1.10015,1.10025,103,1.0,out,why);
   Check(out.direction==1 && out.momentum_pips==1.5,"exact positive threshold emits BUY");
   engine.Consume(1);

   bool accepted=engine.AddTick(1.10200,1.10210,104,1.0,out,why);
   Check(!accepted && engine.Count()==0 && out.direction==0,"jumping tick is discarded and old samples are cleared");
   engine.AddTick(1.10201,1.10211,105,1.0,out,why);
   engine.AddTick(1.10206,1.10216,106,1.0,out,why);
   Check(engine.Count()==2 && out.direction==0,"shifted price regime starts a fresh warmup");
   engine.AddTick(1.10216,1.10226,107,1.0,out,why);
   Check(out.direction==1,"same direction can signal again after jump recovery");
   engine.Consume(1);

   engine.AddTick(1.10220,1.10230,227,1.0,out,why);
   Check(engine.Count()==4,"gap equal to configured maximum retains samples");
   engine.AddTick(1.09800,1.09810,348,1.0,out,why);
   Check(engine.Count()==1 && out.direction==0,"gap over limit seeds a fresh window even across a large price change");
   engine.AddTick(1.09795,1.09805,349,1.0,out,why);
   engine.AddTick(1.09785,1.09795,350,1.0,out,why);
   Check(out.direction==-1 && out.momentum_pips==-1.5,"exact negative threshold emits SELL after gap warmup");
   engine.AddTick(1.09784,1.09794,349,1.0,out,why);
   Check(engine.Count()==1 && out.direction==0,"backward timestamp resets the window");

   Check(engine.Init(2,1.5,0.0001,0.0,5.0,0,0),"gap timer can be disabled");
   engine.AddTick(1.10000,1.10010,100,0,out,why);
   engine.AddTick(1.10050,1.10060,500,0,out,why);
   Check(engine.Count()==2 && out.direction==1,"gap disabled and exact jump ceiling accepted");
   Print("Unit test failures: ",g_failures);
  }
