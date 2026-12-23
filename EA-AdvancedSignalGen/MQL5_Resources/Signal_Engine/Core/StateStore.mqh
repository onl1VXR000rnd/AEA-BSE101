//+------------------------------------------------------------------+
//| StateStore.mqh                                                    |
//| Versioned text persistence for per-chart HUD and engine state     |
//+------------------------------------------------------------------+
#ifndef ASG_STATE_STORE_MQH
#define ASG_STATE_STORE_MQH

#include "Types.mqh"
#include "Logger.mqh"
#include "../Config/ProfilePresets.mqh"
#include "../Config/StylePresets.mqh"

class CStateStore
  {
private:
   static string           BuildPath(const long chart_id)
     {
      return ASG_STATE_FOLDER + "\\" + ASG_STATE_FILE_PREFIX +
             IntegerToString(chart_id) + ".txt";
     }

   static void             Normalize(SAsgState &state, const SAsgState &defaults)
     {
      state.profile = CProfilePresets::FromIndex((int)state.profile);
      state.style   = CStylePresets::FromIndex((int)state.style);
      state.strategy = CStylePresets::StrategyFromIndex((int)state.strategy);

      if(state.zoom_index < 0 || state.zoom_index >= ASG_ZOOM_COUNT)
         state.zoom_index = defaults.zoom_index;
      if(state.active_tab < 0 || state.active_tab >= ASG_TAB_COUNT)
         state.active_tab = defaults.active_tab;
      if(state.risk_percent < ASG_RISK_MIN_PERCENT || state.risk_percent > ASG_RISK_MAX_PERCENT)
        {
         state.risk_percent = defaults.risk_percent;
         state.risk_custom  = defaults.risk_custom;
        }
      if(!state.risk_custom)
         state.risk_percent = CStylePresets::Get(state.style).default_risk_percent;
     }

public:
   static bool             Exists(const long chart_id)
     {
      return FileIsExist(BuildPath(chart_id));
     }

   static bool             Load(const long chart_id, SAsgState &state,
                                const SAsgState &defaults, const bool restore_defaults_on_invalid,
                                CLogger *logger)
     {
      string path = BuildPath(chart_id);
      if(!FileIsExist(path))
         return false;

      int handle = FileOpen(path, FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE);
      if(handle == INVALID_HANDLE)
        {
         if(logger != NULL)
            logger->Warn("State file could not be opened; defaults applied");
         return false;
        }

      SAsgState loaded = defaults;
      int version = -1;
      bool has_version = false;

      while(!FileIsEnding(handle))
        {
         string line = FileReadString(handle);
         StringTrimLeft(line);
         StringTrimRight(line);
         if(line == "")
            continue;
         int separator = StringFind(line, "=");
         if(separator <= 0)
            continue;

         string key = StringSubstr(line, 0, separator);
         string value = StringSubstr(line, separator + 1);
         StringTrimLeft(key);
         StringTrimRight(key);
         StringTrimLeft(value);
         StringTrimRight(value);

         if(key == "version")
           {
            version = (int)StringToInteger(value);
            has_version = true;
           }
         else if(key == "profile")
            loaded.profile = CProfilePresets::FromIndex((int)StringToInteger(value));
         else if(key == "strategy")
            loaded.strategy = CStylePresets::StrategyFromIndex((int)StringToInteger(value));
         else if(key == "style")
            loaded.style = CStylePresets::FromIndex((int)StringToInteger(value));
         else if(key == "smc_enabled")
            loaded.smc_enabled = (StringToInteger(value) != 0);
         else if(key == "scanner_enabled")
            loaded.scanner_enabled = (StringToInteger(value) != 0);
         else if(key == "zoom_index")
            loaded.zoom_index = (int)StringToInteger(value);
         else if(key == "collapsed")
            loaded.collapsed = (StringToInteger(value) != 0);
         else if(key == "active_tab")
            loaded.active_tab = (ENUM_ASG_TAB)(int)StringToInteger(value);
         else if(key == "risk_percent")
            loaded.risk_percent = StringToDouble(value);
         else if(key == "risk_custom")
            loaded.risk_custom = (StringToInteger(value) != 0);
         else if(key == "engine_was_running")
            loaded.engine_was_running = (StringToInteger(value) != 0);
         else if(key == "filter_flags")
            loaded.filter_flags = (int)StringToInteger(value);
         else if(key == "overlay_flags")
            loaded.overlay_flags = (int)StringToInteger(value);
         else if(key == "alert_sound")
            loaded.alert_sound = (StringToInteger(value) != 0);
         else if(key == "alert_push")
            loaded.alert_push = (StringToInteger(value) != 0);
        }
      FileClose(handle);

      if(!has_version || version != ASG_STATE_VERSION)
        {
         if(logger != NULL)
           {
            if(!has_version)
               logger->Warn("State file has no version; defaults applied");
            else
               logger->Warn(StringFormat("Unknown state version %d; defaults applied", version));
           }
         if(restore_defaults_on_invalid)
            state = defaults;
         return false;
        }

      Normalize(loaded, defaults);
      state = loaded;
      return true;
     }

   static bool             Save(const long chart_id, const SAsgState &state, CLogger *logger)
     {
      FolderCreate(ASG_STATE_FOLDER);
      string path = BuildPath(chart_id);
      int handle = FileOpen(path, FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE);
      if(handle == INVALID_HANDLE)
        {
         if(logger != NULL)
            logger->Warn(StringFormat("State file could not be written, code %d", GetLastError()));
         return false;
        }

      FileWriteString(handle, "version=" + IntegerToString(ASG_STATE_VERSION) + "\r\n");
      FileWriteString(handle, "profile=" + IntegerToString((int)state.profile) + "\r\n");
      FileWriteString(handle, "strategy=" + IntegerToString((int)state.strategy) + "\r\n");
      FileWriteString(handle, "style=" + IntegerToString((int)state.style) + "\r\n");
      FileWriteString(handle, "smc_enabled=" + IntegerToString(state.smc_enabled ? 1 : 0) + "\r\n");
      FileWriteString(handle, "scanner_enabled=" + IntegerToString(state.scanner_enabled ? 1 : 0) + "\r\n");
      FileWriteString(handle, "zoom_index=" + IntegerToString(state.zoom_index) + "\r\n");
      FileWriteString(handle, "collapsed=" + IntegerToString(state.collapsed ? 1 : 0) + "\r\n");
      FileWriteString(handle, "active_tab=" + IntegerToString((int)state.active_tab) + "\r\n");
      FileWriteString(handle, "risk_percent=" + DoubleToString(state.risk_percent, 2) + "\r\n");
      FileWriteString(handle, "risk_custom=" + IntegerToString(state.risk_custom ? 1 : 0) + "\r\n");
      FileWriteString(handle, "engine_was_running=" + IntegerToString(state.engine_was_running ? 1 : 0) + "\r\n");
      FileWriteString(handle, "filter_flags=" + IntegerToString(state.filter_flags) + "\r\n");
      FileWriteString(handle, "overlay_flags=" + IntegerToString(state.overlay_flags) + "\r\n");
      FileWriteString(handle, "alert_sound=" + IntegerToString(state.alert_sound ? 1 : 0) + "\r\n");
      FileWriteString(handle, "alert_push=" + IntegerToString(state.alert_push ? 1 : 0) + "\r\n");
      FileFlush(handle);
      FileClose(handle);
      if(logger != NULL)
         logger->Debug("State saved");
      return true;
     }
  };

#endif // ASG_STATE_STORE_MQH
