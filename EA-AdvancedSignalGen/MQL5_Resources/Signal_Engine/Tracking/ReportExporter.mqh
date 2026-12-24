//+------------------------------------------------------------------+
//| ReportExporter.mqh                                                |
//| CSV export of closed signals, rejects and tester score value      |
//+------------------------------------------------------------------+
#ifndef ASG_REPORT_EXPORTER_MQH
#define ASG_REPORT_EXPORTER_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"
#include "../Config/ProfilePresets.mqh"
#include "VirtualTracker.mqh"
#include "Scorecard.mqh"

class CReportExporter
  {
private:
   static string           TimeframeLabel(const ENUM_TIMEFRAMES timeframe)
     {
      string text = EnumToString(timeframe);
      StringReplace(text, "PERIOD_", "");
      return text;
     }

   static string           CsvEscape(const string value)
     {
      string text = value;
      StringReplace(text, ",", ";");
      return text;
     }

   static bool             EnsureCommonFolder(void)
     {
      if(!FolderCreate(ASG_SIGNALS_FOLDER, FILE_COMMON))
        {
         int error_code = GetLastError();
         if(error_code != 5019 && error_code != 0)
            return false;
        }
      return true;
     }

   static bool             WriteLine(const string file_name, const string header, const string line)
     {
      if(!EnsureCommonFolder())
         return false;
      string path = ASG_SIGNALS_FOLDER + "\\" + file_name;
      bool exists = FileIsExist(path, FILE_COMMON);
      int handle = FileOpen(path, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON |
                            FILE_SHARE_READ | FILE_SHARE_WRITE);
      if(handle == INVALID_HANDLE)
         return false;
      if(exists && FileSize(handle) == 0)
         exists = false;
      FileSeek(handle, 0, SEEK_END);
      bool ok = true;
      if(!exists && StringLen(header) > 0)
         ok = (FileWriteString(handle, header + "\r\n") >= 0);
      if(ok)
         ok = (FileWriteString(handle, line + "\r\n") >= 0);
      if(ok)
         FileFlush(handle);
      FileClose(handle);
      return ok;
     }

public:
   static bool             EnsureFolders(void)
     {
      FolderCreate(ASG_STATE_FOLDER);
      return EnsureCommonFolder();
     }

   static bool             AppendClosed(const STrackRecord &record)
     {
      string header = "id,symbol,tf,profile,strategy,style,session,view,origin,bar_time_utc,"
                      "direction,score,grade,tags,entry,sl,tp1,tp2,atr,cost_r,result_tp1_r,"
                      "result_tp2_r,mfe_r,mae_r,spread_stop,smc_enabled,mod_smc,smc_summary,ea_version";
      string file_name = "signals_" + record.symbol + "_" + TimeframeLabel(record.timeframe) + ".csv";
      string view = "LIVE";
      if(record.origin == ASG_ORIGIN_SHADOW)
         view = "SHADOW";
      else if(record.origin == ASG_ORIGIN_PARALLEL)
         view = "PARALLEL";
      else if(record.origin == ASG_ORIGIN_HIST)
         view = "HIST";
      string line = IntegerToString((long)record.id) + "," +
                    record.symbol + "," + TimeframeLabel(record.timeframe) + "," +
                    CProfilePresets::Name(record.profile) + "," +
                    IntegerToString((int)record.strategy) + "," +
                    IntegerToString((int)record.style) + "," +
                    IntegerToString((int)record.session) + "," + view + "," +
                    IntegerToString((int)record.origin) + "," +
                    TimeToString(record.bar_time_utc, TIME_DATE | TIME_MINUTES | TIME_SECONDS) + "," +
                    ((record.direction == ASG_DIRECTION_BUY) ? "BUY" : "SELL") + "," +
                    IntegerToString(record.score) + "," +
                    IntegerToString((int)record.grade) + "," +
                    IntegerToString(record.tags) + "," +
                    DoubleToString(record.signal_entry, 6) + "," +
                    DoubleToString(record.sl, 6) + "," +
                    DoubleToString(record.tp1, 6) + "," +
                    DoubleToString(record.tp2, 6) + "," +
                    DoubleToString(record.atr, 6) + "," +
                    DoubleToString(record.cost_r, 4) + "," +
                    DoubleToString(record.result_tp1_r, 4) + "," +
                    DoubleToString(record.result_tp2_r, 4) + "," +
                    DoubleToString(record.mfe_r, 4) + "," +
                    DoubleToString(record.mae_r, 4) + "," +
                    IntegerToString(record.spread_stop ? 1 : 0) + "," +
                    IntegerToString(record.smc_enabled ? 1 : 0) + "," +
                    IntegerToString(record.mod_smc) + "," +
                    CsvEscape(record.smc_summary) + "," +
                    ASG_VERSION;
      return WriteLine(file_name, header, line);
     }

   static bool             AppendReject(const string symbol, const ENUM_TIMEFRAMES timeframe,
                                        const ENUM_ASG_PROFILE profile, const datetime bar_time_utc,
                                        const ENUM_ASG_REJECT_REASON reason, const string text)
     {
      string header = "bar_time_utc,symbol,tf,profile,reason,text";
      string file_name = "rejects_" + symbol + "_" + TimeframeLabel(timeframe) + ".csv";
      string line = TimeToString(bar_time_utc, TIME_DATE | TIME_MINUTES | TIME_SECONDS) + "," +
                    symbol + "," + TimeframeLabel(timeframe) + "," +
                    CProfilePresets::Name(profile) + "," +
                    IntegerToString((int)reason) + "," + CsvEscape(text);
      return WriteLine(file_name, header, line);
     }

   static bool             ExportMetrics(const CScorecard &scorecard, const string symbol,
                                         const ENUM_TIMEFRAMES timeframe)
     {
      string header = "scope,profile,count,win_pct,pf,expectancy_r,tp2_expectancy_r,max_dd_r,"
                      "max_lose_streak,last50_expectancy,avg_mfe,avg_mae,avg_cost,low_sample,weak_last50";
      string file_name = "metrics_" + symbol + "_" + TimeframeLabel(timeframe) + ".csv";
      SScoreMetrics metrics;
      scorecard.Overall(metrics);
      string line = "OVERALL,ALL," + MetricsLine(metrics);
      bool ok = WriteLine(file_name, header, line);
      for(int p = 0; p < ASG_PROFILE_COUNT; p++)
        {
         ENUM_ASG_PROFILE profile = (ENUM_ASG_PROFILE)p;
         scorecard.ByProfile(profile, metrics);
         string row = "PROFILE," + CProfilePresets::Name(profile) + "," + MetricsLine(metrics);
         if(!WriteLine(file_name, "", row))
            ok = false;
        }
      for(int s = 0; s < ASG_SESSION_COUNT; s++)
        {
         scorecard.BySession((ENUM_ASG_SESSION)s, metrics);
         string row = "SESSION," + IntegerToString(s) + "," + MetricsLine(metrics);
         if(!WriteLine(file_name, "", row))
            ok = false;
        }
      return ok;
     }

   static string           MetricsLine(const SScoreMetrics &metrics)
     {
      return IntegerToString(metrics.count) + "," +
             DoubleToString(metrics.win_pct, 2) + "," +
             DoubleToString(metrics.profit_factor, 3) + "," +
             DoubleToString(metrics.expectancy_r, 4) + "," +
             DoubleToString(metrics.tp2_expectancy_r, 4) + "," +
             DoubleToString(metrics.max_dd_r, 3) + "," +
             IntegerToString(metrics.max_lose_streak) + "," +
             DoubleToString(metrics.last50_expectancy_r, 4) + "," +
             DoubleToString(metrics.avg_mfe_r, 3) + "," +
             DoubleToString(metrics.avg_mae_r, 3) + "," +
             DoubleToString(metrics.avg_cost_r, 4) + "," +
             IntegerToString(metrics.low_sample ? 1 : 0) + "," +
             IntegerToString(metrics.weak_last50 ? 1 : 0);
     }

   static double           TesterValue(const CScorecard &scorecard, const ENUM_ASG_PROFILE profile)
     {
      SScoreMetrics metrics;
      scorecard.ByProfile(profile, metrics);
      if(metrics.count < 100)
         return 0.0;
      return metrics.expectancy_r * MathSqrt((double)metrics.count);
     }
  };

#endif // ASG_REPORT_EXPORTER_MQH
