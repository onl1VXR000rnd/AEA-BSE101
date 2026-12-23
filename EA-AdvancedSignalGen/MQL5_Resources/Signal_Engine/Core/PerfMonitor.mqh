//+------------------------------------------------------------------+
//| PerfMonitor.mqh                                                   |
//| Lightweight latency and chart object counters for hardening      |
//+------------------------------------------------------------------+
#ifndef ASG_PERF_MONITOR_MQH
#define ASG_PERF_MONITOR_MQH

#include "Defines.mqh"
#include "Logger.mqh"

class CPerfMonitor
  {
private:
   bool                    m_enabled;
   int                     m_tick_count;
   ulong                   m_tick_sum_us;
   ulong                   m_tick_max_us;
   int                     m_bar_count;
   ulong                   m_bar_sum_us;
   ulong                   m_bar_max_us;
   int                     m_hud_count;
   ulong                   m_hud_sum_us;
   ulong                   m_hud_max_us;

   static ulong            Elapsed(const ulong start_us)
     {
      ulong now = GetMicrosecondCount();
      return (now >= start_us) ? (now - start_us) : 0;
     }

   void                    AddSample(const ulong elapsed, int &count, ulong &sum, ulong &peak)
     {
      count++;
      sum += elapsed;
      if(elapsed > peak)
         peak = elapsed;
     }

public:
                        CPerfMonitor(void)
     {
      m_enabled = true;
      Reset();
     }

   void                    Reset(void)
     {
      m_tick_count = 0;
      m_tick_sum_us = 0;
      m_tick_max_us = 0;
      m_bar_count = 0;
      m_bar_sum_us = 0;
      m_bar_max_us = 0;
      m_hud_count = 0;
      m_hud_sum_us = 0;
      m_hud_max_us = 0;
     }

   void                    SetEnabled(const bool enabled) { m_enabled = enabled; }
   bool                    Enabled(void) const { return m_enabled; }

   ulong                   Begin(void) const
     {
      return m_enabled ? GetMicrosecondCount() : 0;
     }

   void                    RecordTick(const ulong start_us)
     {
      if(!m_enabled || start_us == 0)
         return;
      AddSample(Elapsed(start_us), m_tick_count, m_tick_sum_us, m_tick_max_us);
     }

   void                    RecordBar(const ulong start_us)
     {
      if(!m_enabled || start_us == 0)
         return;
      AddSample(Elapsed(start_us), m_bar_count, m_bar_sum_us, m_bar_max_us);
     }

   void                    RecordHud(const ulong start_us)
     {
      if(!m_enabled || start_us == 0)
         return;
      AddSample(Elapsed(start_us), m_hud_count, m_hud_sum_us, m_hud_max_us);
     }

   int                     TickCount(void) const { return m_tick_count; }
   int                     BarCount(void) const { return m_bar_count; }
   int                     HudCount(void) const { return m_hud_count; }
   ulong                   TickMaxUs(void) const { return m_tick_max_us; }
   ulong                   BarMaxUs(void) const { return m_bar_max_us; }
   ulong                   HudMaxUs(void) const { return m_hud_max_us; }

   void                    Log(CLogger *logger, const long chart_id)
     {
      if(logger == NULL || !m_enabled)
         return;
      int objects = (int)ObjectsTotal(chart_id, -1, -1);
      string summary = StringFormat(
                          "Performance: ticks=%d avg=%.1fus max=%.1fus | bars=%d avg=%.1fus max=%.1fus | hud=%d avg=%.1fus max=%.1fus | objects=%d",
                          m_tick_count,
                          (m_tick_count > 0) ? (double)m_tick_sum_us / m_tick_count : 0.0,
                          (double)m_tick_max_us,
                          m_bar_count,
                          (m_bar_count > 0) ? (double)m_bar_sum_us / m_bar_count : 0.0,
                          (double)m_bar_max_us,
                          m_hud_count,
                          (m_hud_count > 0) ? (double)m_hud_sum_us / m_hud_count : 0.0,
                          (double)m_hud_max_us,
                          objects);
      logger.Info(summary);
      if(m_tick_max_us > ASG_PERF_TICK_BUDGET_US)
         logger.Warn(StringFormat("Performance budget exceeded: OnTick max %.1fus above %dus",
                                  (double)m_tick_max_us, ASG_PERF_TICK_BUDGET_US));
      if(m_bar_max_us > ASG_PERF_BAR_BUDGET_US)
         logger.Warn(StringFormat("Performance budget exceeded: closed bar max %.1fus above %dus",
                                  (double)m_bar_max_us, ASG_PERF_BAR_BUDGET_US));
      if(objects > ASG_PERF_OBJECT_LIMIT)
         logger.Warn(StringFormat("Performance budget exceeded: %d chart objects above %d",
                                  objects, ASG_PERF_OBJECT_LIMIT));
     }
  };

#endif // ASG_PERF_MONITOR_MQH
