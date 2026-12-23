//+------------------------------------------------------------------+
//| Logger.mqh                                                        |
//| Recent log ring for the HUD and persistent daily log files        |
//+------------------------------------------------------------------+
#ifndef ASG_LOGGER_MQH
#define ASG_LOGGER_MQH

#include "Types.mqh"

class CLogger
  {
private:
   SLogEntry               m_entries[200];
   int                     m_write_index;
   int                     m_entry_count;
   bool                    m_debug_enabled;
   bool                    m_initialized;

   static string           LevelTag(const ENUM_ASG_LOG_LEVEL level)
     {
      if(level == ASG_LOG_SIGNAL)
         return "SIGNAL";
      if(level == ASG_LOG_REJECT)
         return "REJECT";
      if(level == ASG_LOG_WARN)
         return "WARN";
      if(level == ASG_LOG_ERROR)
         return "ERROR";
      if(level == ASG_LOG_DEBUG)
         return "DEBUG";
      return "INFO";
     }

   void                    Store(const ENUM_ASG_LOG_LEVEL level, const string message)
     {
      if(!m_initialized)
         return;
      if(level == ASG_LOG_DEBUG && !m_debug_enabled)
         return;

      m_entries[m_write_index].time_utc    = TimeGMT();
      m_entries[m_write_index].time_server = TimeTradeServer();
      m_entries[m_write_index].time_local  = TimeLocal();
      m_entries[m_write_index].level       = level;
      m_entries[m_write_index].message     = message;

      m_write_index = (m_write_index + 1) % 200;
      if(m_entry_count < 200)
         m_entry_count++;
     }

   void                    WriteFile(const ENUM_ASG_LOG_LEVEL level, const string message)
     {
      string date_part = TimeToString(TimeLocal(), TIME_DATE);
      StringReplace(date_part, ".", "");
      string file_name = ASG_LOG_FILE_PREFIX + date_part + ".txt";
      string path = ASG_LOG_FOLDER + "\\" + file_name;

      int handle = FileOpen(path, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE);
      if(handle == INVALID_HANDLE)
         return;

      string line = TimeToString(TimeLocal(), TIME_DATE | TIME_SECONDS) + " local | " +
                    TimeToString(TimeTradeServer(), TIME_DATE | TIME_SECONDS) + " server | " +
                    TimeToString(TimeGMT(), TIME_DATE | TIME_SECONDS) + " UTC | [" +
                    LevelTag(level) + "] " + message;
      FileSeek(handle, 0, SEEK_END);
      FileWriteString(handle, line + "\r\n");
      FileFlush(handle);
      FileClose(handle);
     }

   void                    Emit(const ENUM_ASG_LOG_LEVEL level, const string message)
     {
      if(!m_initialized)
         return;
      if(level == ASG_LOG_DEBUG && !m_debug_enabled)
         return;
      Store(level, message);
      WriteFile(level, message);
     }

public:
                        CLogger(void)
     {
      m_write_index   = 0;
      m_entry_count   = 0;
      m_debug_enabled = false;
      m_initialized   = false;
     }

   bool                    Init(const bool debug_enabled)
     {
      m_write_index   = 0;
      m_entry_count   = 0;
      m_debug_enabled = debug_enabled;
      m_initialized   = true;
      FolderCreate(ASG_LOG_FOLDER);
      return true;
     }

   void                    Deinit(void)
     {
      m_initialized = false;
     }

   void                    Info(const string message)   { Emit(ASG_LOG_INFO,   message); }
   void                    Signal(const string message) { Emit(ASG_LOG_SIGNAL, message); }
   void                    Reject(const string message) { Emit(ASG_LOG_REJECT, message); }
   void                    Warn(const string message)   { Emit(ASG_LOG_WARN,   message); }
   void                    Error(const string message)  { Emit(ASG_LOG_ERROR,  message); }
   void                    Debug(const string message)  { Emit(ASG_LOG_DEBUG,  message); }

   bool                    IsDebugEnabled(void) const
     {
      return m_debug_enabled;
     }

   int                     VisibleCount(void) const
     {
      return m_entry_count;
     }

   bool                    GetRecent(const int offset_from_newest, SLogEntry &entry) const
     {
      if(offset_from_newest < 0 || offset_from_newest >= m_entry_count)
         return false;
      int index = m_write_index - 1 - offset_from_newest;
      while(index < 0)
         index += 200;
      entry = m_entries[index];
      return true;
     }

   bool                    GetRecentVisible(const int offset_from_newest, SLogEntry &entry) const
     {
      int found = 0;
      for(int i = 0; i < m_entry_count; i++)
        {
         SLogEntry candidate;
         if(!GetRecent(i, candidate))
            break;
         if(candidate.level == ASG_LOG_DEBUG)
            continue;
         if(found == offset_from_newest)
           {
            entry = candidate;
            return true;
           }
         found++;
        }
      return false;
     }
  };

#endif // ASG_LOGGER_MQH
