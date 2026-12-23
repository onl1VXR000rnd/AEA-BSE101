//+------------------------------------------------------------------+
//| GateRegistry.mqh                                                  |
//| Gate-test approval matrix for Auto mode strategy routing          |
//+------------------------------------------------------------------+
#ifndef ASG_GATE_REGISTRY_MQH
#define ASG_GATE_REGISTRY_MQH

#include "../Core/Defines.mqh"
#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"
#include "../Core/Enums.mqh"

class CGateRegistry
  {
private:
   bool                    m_approved[ASG_STRATEGY_COUNT][ASG_PROFILE_COUNT][ASG_STYLE_COUNT][ASG_SYMBOL_CLASS_COUNT];
   string                  m_filename;
   string                  m_path;
   long                    m_last_write;
   int                     m_approved_count;
   int                     m_invalid_rows;
   bool                    m_loaded;
   bool                    m_missing_logged;
   CLogger                 *m_logger;

   void                    Clear(void)
     {
      for(int s = 0; s < ASG_STRATEGY_COUNT; s++)
         for(int p = 0; p < ASG_PROFILE_COUNT; p++)
            for(int y = 0; y < ASG_STYLE_COUNT; y++)
               for(int c = 0; c < ASG_SYMBOL_CLASS_COUNT; c++)
                  m_approved[s][p][y][c] = false;
      m_approved_count = 0;
      m_invalid_rows = 0;
     }

   static bool             Normalize(string &text)
     {
      StringTrimLeft(text);
      StringTrimRight(text);
      StringToUpper(text);
      return (StringLen(text) > 0);
     }

   static bool             ParseStrategy(const string raw, ENUM_ASG_STRATEGY &strategy)
     {
      string text = raw;
      if(!Normalize(text))
         return false;
      if(text == "S1" || text == "TREND_PULLBACK" || text == "0")
        {
         strategy = ASG_STRATEGY_TREND_PULLBACK;
         return true;
        }
      if(text == "S2" || text == "DONCHIAN" || text == "DONCHIAN_BREAKOUT" || text == "1")
        {
         strategy = ASG_STRATEGY_DONCHIAN;
         return true;
        }
      if(text == "S3" || text == "MEAN_REVERSION" || text == "2")
        {
         strategy = ASG_STRATEGY_MEAN_REVERSION;
         return true;
        }
      if(text == "S4" || text == "SESSION_BREAKOUT" || text == "SESSION_BREAK" || text == "3")
        {
         strategy = ASG_STRATEGY_SESSION_BREAK;
         return true;
        }
      if(text == "S5" || text == "PRICE_ACTION" || text == "PRICE_ACTION_SR" || text == "4")
        {
         strategy = ASG_STRATEGY_PRICE_ACTION;
         return true;
        }
      return false;
     }

   static bool             ParseProfile(const string raw, ENUM_ASG_PROFILE &profile)
     {
      string text = raw;
      if(!Normalize(text))
         return false;
      if(text == "STANDARD" || text == "STD" || text == "0")
        {
         profile = ASG_PROFILE_STANDARD;
         return true;
        }
      if(text == "ADAPTIVE" || text == "ADAPT" || text == "1")
        {
         profile = ASG_PROFILE_ADAPTIVE;
         return true;
        }
      if(text == "AGGRESSIVE" || text == "AGG" || text == "2")
        {
         profile = ASG_PROFILE_AGGRESSIVE;
         return true;
        }
      return false;
     }

   static bool             ParseStyle(const string raw, ENUM_ASG_STYLE &style)
     {
      string text = raw;
      if(!Normalize(text))
         return false;
      if(text == "SCALPING" || text == "SCALP" || text == "0")
        {
         style = ASG_STYLE_SCALPING;
         return true;
        }
      if(text == "DAY" || text == "1")
        {
         style = ASG_STYLE_DAY;
         return true;
        }
      if(text == "SWING" || text == "2")
        {
         style = ASG_STYLE_SWING;
         return true;
        }
      if(text == "POSITION" || text == "POS" || text == "3")
        {
         style = ASG_STYLE_POSITION;
         return true;
        }
      return false;
     }

   static bool             ParseSymbolClass(const string raw, ENUM_ASG_SYMBOL_CLASS &symbol_class)
     {
      string text = raw;
      if(!Normalize(text))
         return false;
      if(text == "FOREX" || text == "FX" || text == "0")
        {
         symbol_class = ASG_CLASS_FOREX;
         return true;
        }
      if(text == "METAL" || text == "METALS" || text == "GOLD" || text == "XAU" || text == "1")
        {
         symbol_class = ASG_CLASS_METAL;
         return true;
        }
      if(text == "INDEX" || text == "INDICES" || text == "US100" || text == "2")
        {
         symbol_class = ASG_CLASS_INDEX;
         return true;
        }
      if(text == "CRYPTO" || text == "3")
        {
         symbol_class = ASG_CLASS_CRYPTO;
         return true;
        }
      if(text == "OTHER" || text == "CFD" || text == "4")
        {
         symbol_class = ASG_CLASS_OTHER;
         return true;
        }
      return false;
     }

   static bool             ParseApproved(const string raw, bool &approved)
     {
      string text = raw;
      if(!Normalize(text))
         return false;
      if(text == "1" || text == "TRUE" || text == "YES" || text == "ON" ||
         text == "APPROVED" || text == "PASS" || text == "PASSED")
        {
         approved = true;
         return true;
        }
      if(text == "0" || text == "FALSE" || text == "NO" || text == "OFF" ||
         text == "REJECTED" || text == "FAIL" || text == "FAILED")
        {
         approved = false;
         return true;
        }
      return false;
     }

   void                    BuildPath(void)
     {
      if(StringLen(m_filename) == 0)
        {
         m_path = "";
         return;
        }
      if(StringFind(m_filename, "\\") >= 0 || StringFind(m_filename, "/") >= 0)
         m_path = m_filename;
      else
         m_path = ASG_STATE_FOLDER + "\\" + m_filename;
     }

   int                     CountApproved(void) const
     {
      int total = 0;
      for(int s = 0; s < ASG_STRATEGY_COUNT; s++)
         for(int p = 0; p < ASG_PROFILE_COUNT; p++)
            for(int y = 0; y < ASG_STYLE_COUNT; y++)
               for(int c = 0; c < ASG_SYMBOL_CLASS_COUNT; c++)
                  if(m_approved[s][p][y][c])
                     total++;
      return total;
     }

public:
                        CGateRegistry(void)
     {
      m_filename = "";
      m_path = "";
      m_last_write = -1;
      m_approved_count = 0;
      m_invalid_rows = 0;
      m_loaded = false;
      m_missing_logged = false;
      m_logger = NULL;
      Clear();
     }

   void                    Init(CLogger *logger)
     {
      m_logger = logger;
     }

   bool                    Load(const string filename, CLogger *logger)
     {
      if(logger != NULL)
         m_logger = logger;
      m_filename = filename;
      BuildPath();
      Clear();
      m_loaded = false;

      if(StringLen(m_path) == 0 || !FileIsExist(m_path))
        {
         m_last_write = -1;
         if(!m_missing_logged && m_logger != NULL)
           {
            m_logger.Info(StringFormat("Auto gate approvals file not found: %s; Auto will fail closed",
                                       (StringLen(m_path) > 0) ? m_path : "(empty filename)"));
            m_missing_logged = true;
           }
         return false;
        }

      m_missing_logged = false;
      m_last_write = FileGetInteger(m_path, FILE_MODIFY_DATE);
      int handle = FileOpen(m_path, FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE);
      if(handle == INVALID_HANDLE)
        {
         if(m_logger != NULL)
            m_logger.Warn(StringFormat("Auto gate approvals could not be opened: %s (code %d)",
                                       m_path, GetLastError()));
         return false;
        }

      while(!FileIsEnding(handle))
        {
         string line = FileReadString(handle);
         StringTrimLeft(line);
         StringTrimRight(line);
         if(StringLen(line) == 0 || StringGetCharacter(line, 0) == '#' ||
            StringGetCharacter(line, 0) == '/' || StringGetCharacter(line, 0) == ';')
            continue;
         string parts[];
         int fields = StringSplit(line, ',', parts);
         if(fields < 5)
           {
            m_invalid_rows++;
            continue;
           }
         string head = parts[0];
         Normalize(head);
         if(StringFind(head, "STRATEGY") >= 0)
            continue;

         ENUM_ASG_STRATEGY strategy = ASG_STRATEGY_TREND_PULLBACK;
         ENUM_ASG_PROFILE profile = ASG_PROFILE_STANDARD;
         ENUM_ASG_STYLE style = ASG_STYLE_DAY;
         ENUM_ASG_SYMBOL_CLASS symbol_class = ASG_CLASS_FOREX;
         bool approved = false;
         if(!ParseStrategy(parts[0], strategy) || !ParseProfile(parts[1], profile) ||
            !ParseStyle(parts[2], style) || !ParseSymbolClass(parts[3], symbol_class) ||
            !ParseApproved(parts[4], approved))
           {
            m_invalid_rows++;
            continue;
           }
         m_approved[(int)strategy][(int)profile][(int)style][(int)symbol_class] = approved;
        }
      FileClose(handle);

      m_approved_count = CountApproved();
      m_loaded = true;
      if(m_logger != NULL)
        {
         m_logger.Info(StringFormat("Auto gate approvals loaded: %d approved combination(s) from %s",
                                    m_approved_count, m_path));
         if(m_invalid_rows > 0)
            m_logger.Warn(StringFormat("Auto gate approvals: %d malformed row(s) ignored",
                                       m_invalid_rows));
        }
      return true;
     }

   bool                    RefreshIfChanged(void)
     {
      if(StringLen(m_path) == 0)
         return false;
      if(!FileIsExist(m_path))
        {
         if(m_loaded || m_approved_count > 0)
            Clear();
         m_loaded = false;
         m_last_write = -1;
         if(!m_missing_logged && m_logger != NULL)
           {
            m_logger.Info(StringFormat("Auto gate approvals file not found: %s; Auto will fail closed",
                                       m_path));
            m_missing_logged = true;
           }
         return false;
        }
      long stamp = FileGetInteger(m_path, FILE_MODIFY_DATE);
      if(m_loaded && stamp == m_last_write)
         return false;
      return Load(m_filename, m_logger);
     }

   bool                    IsApproved(const ENUM_ASG_STRATEGY strategy,
                                      const ENUM_ASG_PROFILE profile,
                                      const ENUM_ASG_STYLE style,
                                      const ENUM_ASG_SYMBOL_CLASS symbol_class) const
     {
      int s = (int)strategy;
      int p = (int)profile;
      int y = (int)style;
      int c = (int)symbol_class;
      if(s < 0 || s >= ASG_STRATEGY_COUNT || strategy == ASG_STRATEGY_AUTO)
         return false;
      if(p < 0 || p >= ASG_PROFILE_COUNT || y < 0 || y >= ASG_STYLE_COUNT ||
         c < 0 || c >= ASG_SYMBOL_CLASS_COUNT)
         return false;
      return m_approved[s][p][y][c];
     }

   int                     ApprovedCount(void) const { return m_approved_count; }
   int                     InvalidRows(void) const { return m_invalid_rows; }
   bool                    Loaded(void) const { return m_loaded; }
   string                  FilePath(void) const { return m_path; }
  };

#endif // ASG_GATE_REGISTRY_MQH
