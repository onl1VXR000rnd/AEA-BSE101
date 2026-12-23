//+------------------------------------------------------------------+
//| SelfTest.mqh                                                      |
//| Deterministic startup self test for core presets and policies     |
//+------------------------------------------------------------------+
#ifndef ASG_SELF_TEST_MQH
#define ASG_SELF_TEST_MQH

#include "../Core/Defines.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Types.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Config/StylePresets.mqh"
#include "../Config/StrategyPresets.mqh"
#include "../Config/GateRegistry.mqh"
#include "../Signal/ScoreEngine.mqh"
#include "../Strategy/AutoRouter.mqh"
#include "../Tracking/Scorecard.mqh"
#include "../Tracking/VirtualTracker.mqh"

class CSelfTest
  {
private:
   static void             Check(const bool condition, const string name,
                                 int &passed, int &failed, CLogger *logger)
     {
      if(condition)
        {
         passed++;
         if(logger != NULL)
            logger.Info("SELF TEST PASS: " + name);
         return;
        }
      failed++;
      if(logger != NULL)
         logger.Error("SELF TEST FAIL: " + name);
     }

   static bool             WriteGateFixture(const string path)
     {
      int handle = FileOpen(path, FILE_WRITE | FILE_TXT | FILE_ANSI);
      if(handle == INVALID_HANDLE)
         return false;
      FileWriteString(handle, "strategy,profile,style,symbol_class,approved\n");
      FileWriteString(handle, "S1,STANDARD,DAY,METAL,true\n");
      FileWriteString(handle, "S4,STANDARD,DAY,METAL,APPROVED\n");
      FileWriteString(handle, "S2,STANDARD,DAY,METAL,false\n");
      FileClose(handle);
      return true;
     }

public:
   static int              Run(CLogger *logger)
     {
      int passed = 0;
      int failed = 0;

      // Preset round trips
      bool presets_ok = true;
      for(int i = 0; i < ASG_PROFILE_COUNT; i++)
        {
         ENUM_ASG_PROFILE profile = CProfilePresets::FromIndex(i);
         if(CProfilePresets::ToIndex(profile) != i || StringLen(CProfilePresets::Name(profile)) == 0)
            presets_ok = false;
        }
      for(int i = 0; i < ASG_STYLE_COUNT; i++)
        {
         ENUM_ASG_STYLE style = CStylePresets::FromIndex(i);
         if(CStylePresets::ToIndex(style) != i || StringLen(CStylePresets::Name(style)) == 0)
            presets_ok = false;
        }
      Check(presets_ok, "profile and style preset round trip", passed, failed, logger);

      bool strategies_ok = (CStrategyPresets::StrategyName(ASG_STRATEGY_AUTO) == "Auto");
      ENUM_ASG_STRATEGY expected[5] =
        {
         ASG_STRATEGY_TREND_PULLBACK, ASG_STRATEGY_DONCHIAN, ASG_STRATEGY_MEAN_REVERSION,
         ASG_STRATEGY_SESSION_BREAK, ASG_STRATEGY_PRICE_ACTION
        };
      for(int i = 0; i < 5; i++)
        {
         ENUM_ASG_STRATEGY strategy = CStylePresets::StrategyFromIndex(i);
         if(strategy != expected[i] || CStylePresets::StrategyToIndex(expected[i]) != i)
            strategies_ok = false;
        }
      Check(strategies_ok, "strategy preset mapping", passed, failed, logger);

      // Score caps and boundaries
      SScoreResult high;
      CScoreEngine::Compute(ASG_PROFILE_STANDARD, ASG_STYLE_DAY, ASG_STRATEGY_TREND_PULLBACK,
                            ASG_DIRECTION_BUY, ASG_BIAS_BULLISH, 5.0, ASG_REGIME_TREND,
                            0.7, 0.8, 0.1, 1.2, ASG_SESSION_OVERLAP, ASG_CLASS_METAL,
                            "XAUUSD", 100, 100, 100, high);
      Check(high.mod_macro == 10 && high.mod_smc == 10 && high.bonus_auto == 5,
            "score modifier caps", passed, failed, logger);
      Check(high.score >= 0 && high.score <= 100, "score upper bound", passed, failed, logger);

      SScoreResult low;
      CScoreEngine::Compute(ASG_PROFILE_STANDARD, ASG_STYLE_DAY, ASG_STRATEGY_TREND_PULLBACK,
                            ASG_DIRECTION_BUY, ASG_BIAS_BEARISH, -5.0, ASG_REGIME_SHOCK,
                            0.0, 0.0, 2.0, 0.5, ASG_SESSION_ROLLOVER, ASG_CLASS_METAL,
                            "XAUUSD", -100, -100, -100, low);
      Check(low.mod_macro == -10 && low.mod_smc == -10 && low.bonus_auto == 0,
            "score negative modifier caps", passed, failed, logger);
      Check(low.score >= 0 && low.score <= 100, "score lower bound", passed, failed, logger);

      // Scorecard boundaries
      CScorecard card;
      STrackRecord win;
      win.profile = ASG_PROFILE_STANDARD;
      win.strategy = ASG_STRATEGY_TREND_PULLBACK;
      win.style = ASG_STYLE_DAY;
      win.session = ASG_SESSION_LONDON;
      win.origin = ASG_ORIGIN_LIVE;
      win.closed_tp1 = true;
      win.result_tp1_r = 1.0;
      card.Add(win);
      STrackRecord loss = win;
      loss.result_tp1_r = -1.0;
      card.Add(loss);
      SScoreMetrics metrics;
      card.Overall(metrics);
      Check(metrics.count == 2 && MathAbs(metrics.expectancy_r) < 0.0001 &&
            MathAbs(metrics.profit_factor - 1.0) < 0.0001,
            "scorecard win and loss boundary", passed, failed, logger);

      card.Reset();
      STrackRecord open_only;
      open_only.closed_tp1 = false;
      open_only.closed_tp2 = false;
      card.Add(open_only);
      card.Overall(metrics);
      Check(metrics.count == 0, "scorecard ignores unclosed record", passed, failed, logger);

      // Gate manifest and Auto routing (fail closed unless bypassed)
      FolderCreate(ASG_STATE_FOLDER);
      string fixture_name = "asg_selftest_gate.csv";
      string fixture_path = ASG_STATE_FOLDER + "\\" + fixture_name;
      bool fixture_ok = WriteGateFixture(fixture_path);
      Check(fixture_ok, "self test gate fixture written", passed, failed, logger);

      if(fixture_ok)
        {
         CGateRegistry gate;
         bool loaded = gate.Load(fixture_name, NULL);
         Check(loaded && gate.ApprovedCount() == 2, "gate manifest parse", passed, failed, logger);
         Check(gate.IsApproved(ASG_STRATEGY_TREND_PULLBACK, ASG_PROFILE_STANDARD, ASG_STYLE_DAY,
                               ASG_CLASS_METAL) &&
               !gate.IsApproved(ASG_STRATEGY_DONCHIAN, ASG_PROFILE_STANDARD, ASG_STYLE_DAY,
                                ASG_CLASS_METAL),
               "gate approval lookup", passed, failed, logger);

         SAutoRoute route;
         CAutoRouter::Build(ASG_PROFILE_STANDARD, ASG_REGIME_TREND, false, ASG_STYLE_DAY,
                            ASG_CLASS_METAL, GetPointer(gate), route);
         Check(route.count == 1 && route.entries[0].strategy == ASG_STRATEGY_TREND_PULLBACK,
               "auto route respects approvals", passed, failed, logger);

         SAutoRoute bypass;
         CAutoRouter::Build(ASG_PROFILE_STANDARD, ASG_REGIME_TREND, false, ASG_STYLE_DAY,
                            ASG_CLASS_METAL, GetPointer(gate), bypass, true);
         Check(bypass.count == 3, "auto tester bypass ignores approvals", passed, failed, logger);

         SAutoRoute window;
         CAutoRouter::Build(ASG_PROFILE_STANDARD, ASG_REGIME_RANGE, true, ASG_STYLE_DAY,
                            ASG_CLASS_METAL, GetPointer(gate), window);
         Check(window.count == 1 && window.entries[0].strategy == ASG_STRATEGY_SESSION_BREAK,
               "auto session breakout window override", passed, failed, logger);

         SAutoRoute shock;
         CAutoRouter::Build(ASG_PROFILE_STANDARD, ASG_REGIME_SHOCK, true, ASG_STYLE_DAY,
                            ASG_CLASS_METAL, GetPointer(gate), shock, true);
         Check(shock.count == 0, "auto shock regime stays inert", passed, failed, logger);
        }

      CGateRegistry missing_gate;
      bool missing_loaded = missing_gate.Load("asg_selftest_missing.csv", NULL);
      SAutoRoute missing_route;
      CAutoRouter::Build(ASG_PROFILE_STANDARD, ASG_REGIME_TREND, false, ASG_STYLE_DAY,
                         ASG_CLASS_METAL, GetPointer(missing_gate), missing_route);
      Check(!missing_loaded && missing_route.count == 0,
            "auto fails closed without approvals", passed, failed, logger);

      FileDelete(fixture_path);

      if(logger != NULL)
         logger.Info(StringFormat("SELF TEST SUMMARY: %d passed, %d failed", passed, failed));
      return failed;
     }
  };

#endif // ASG_SELF_TEST_MQH
