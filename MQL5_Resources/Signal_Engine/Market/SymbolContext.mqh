//+------------------------------------------------------------------+
//| SymbolContext.mqh                                                 |
//| Live bid/ask snapshot for the resolved analysis symbol            |
//+------------------------------------------------------------------+
#ifndef ASG_SYMBOL_CONTEXT_MQH
#define ASG_SYMBOL_CONTEXT_MQH

#include "../Core/Types.mqh"

class CSymbolContext
  {
private:
   SResolvedSymbol         m_resolved;
   SSymbolContext          m_context;
   string                  m_broker_symbol;
   string                  m_canonical;
   ENUM_ASG_SYMBOL_CLASS   m_symbol_class;
   int                     m_digits;
   double                  m_point;
   bool                    m_trade_disabled;

public:
                        CSymbolContext(void)
     {
      m_broker_symbol = "";
      m_canonical = "";
      m_symbol_class = ASG_CLASS_OTHER;
      m_digits = 0;
      m_point = 0.0;
      m_trade_disabled = false;
      m_context.valid = false;
      m_context.symbol = "";
      m_context.canonical = "";
      m_context.symbol_class = ASG_CLASS_OTHER;
      m_context.digits = 0;
      m_context.point = 0.0;
      m_context.bid = 0.0;
      m_context.ask = 0.0;
      m_context.spread_price = 0.0;
      m_context.spread_points = 0;
      m_context.tick_time = 0;
      m_context.tick_time_utc = 0;
      m_context.tick_age_seconds = 0;
      m_context.bid_size = 0.0;
      m_context.ask_size = 0.0;
      m_context.stale = false;
      m_context.trade_disabled = false;
      m_context.error = "";
      m_context.updated_utc = 0;
     }

   void                    Init(const SResolvedSymbol &resolved)
     {
      m_resolved = resolved;
      m_broker_symbol = resolved.broker_symbol;
      m_canonical = resolved.canonical;
      m_symbol_class = resolved.symbol_class;
      m_digits = resolved.digits;
      m_point = resolved.point;
      m_trade_disabled = resolved.trade_disabled;
      m_context.symbol = resolved.broker_symbol;
      m_context.canonical = resolved.canonical;
      m_context.symbol_class = resolved.symbol_class;
      m_context.digits = resolved.digits;
      m_context.point = resolved.point;
      m_context.trade_disabled = resolved.trade_disabled;
     }

   bool                    Refresh(const datetime server_now, const datetime utc_now,
                                   const long server_to_utc_offset, const bool market_open)
     {
      m_context.updated_utc = utc_now;
      m_context.error = "";
      m_context.stale = false;

      if(m_broker_symbol == "" || m_point <= 0.0)
        {
         m_context.valid = false;
         m_context.error = "Symbol is not ready";
         return false;
        }

      MqlTick tick;
      if(!SymbolInfoTick(m_broker_symbol, tick))
        {
         m_context.valid = false;
         m_context.error = StringFormat("SymbolInfoTick failed, code %d", GetLastError());
         return false;
        }

      m_context.tick_time = tick.time;
      m_context.tick_time_utc = tick.time - (datetime)server_to_utc_offset;
      m_context.bid = tick.bid;
      m_context.ask = tick.ask;
      m_context.bid_size = 0.0;
      m_context.ask_size = 0.0;
      m_context.tick_age_seconds = (long)server_now - (long)tick.time;
      if(m_context.tick_age_seconds < 0)
         m_context.tick_age_seconds = 0;

      if(tick.bid <= 0.0 || tick.ask <= 0.0 || tick.ask < tick.bid)
        {
         m_context.valid = false;
         m_context.spread_price = 0.0;
         m_context.spread_points = 0;
         m_context.error = "Invalid bid/ask quote";
         return false;
        }

      m_context.spread_price = tick.ask - tick.bid;
      m_context.spread_points = (int)MathRound(m_context.spread_price / m_point);
      m_context.valid = true;
      if(market_open && m_context.tick_age_seconds > ASG_STALE_TICK_SECONDS)
         m_context.stale = true;
      if(!market_open)
         m_context.tick_age_seconds = 0;
      return true;
     }

   bool                    IsFresh(void) const
     {
      return (m_context.valid && !m_context.stale);
     }

   string                  BrokerSymbol(void) const    { return m_broker_symbol; }
   string                  Canonical(void) const       { return m_canonical; }
   ENUM_ASG_SYMBOL_CLASS   SymbolClass(void) const     { return m_symbol_class; }
   int                     Digits(void) const          { return m_digits; }
   double                  Point(void) const           { return m_point; }
   bool                    TradeDisabled(void) const   { return m_trade_disabled; }
   bool                    IsValid(void) const         { return m_context.valid; }
   bool                    IsStale(void) const         { return m_context.stale; }
   double                  Bid(void) const             { return m_context.bid; }
   double                  Ask(void) const             { return m_context.ask; }
   int                     SpreadPoints(void) const    { return m_context.spread_points; }
   double                  SpreadPrice(void) const     { return m_context.spread_price; }

   void                    CopyTo(SSymbolContext &target) const
     {
      target = m_context;
     }
  };

#endif // ASG_SYMBOL_CONTEXT_MQH
