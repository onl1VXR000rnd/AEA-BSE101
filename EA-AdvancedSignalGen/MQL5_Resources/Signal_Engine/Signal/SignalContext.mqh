//+------------------------------------------------------------------+
//| SignalContext.mqh                                                 |
//| Per-close snapshot of bars, indicators, bias and market state     |
//+------------------------------------------------------------------+
#ifndef ASG_SIGNAL_CONTEXT_MQH
#define ASG_SIGNAL_CONTEXT_MQH

#include "../Core/Types.mqh"
#include "../Market/MarketLayer.mqh"
#include "../Market/IndicatorPool.mqh"
#include "../Strategy/CandlePatterns.mqh"

class CSignalContext
  {
public:
   bool                    ready;
   string                  error;
   string                  symbol;
   string                  canonical;
   ENUM_ASG_SYMBOL_CLASS   symbol_class;
   ENUM_TIMEFRAMES         signal_tf;
   ENUM_TIMEFRAMES         bias_tf;
   datetime                server_time;
   datetime                utc_time;
   ENUM_ASG_SESSION        session;
   bool                    rollover_risk;
   int                     digits;
   double                  point;
   double                  bid;
   double                  ask;
   double                  spread_price;
   int                     spread_points;
   double                  atr;
   double                  atr_ratio;
   double                  adx;
   double                  adx_bias;
   double                  adx_max_10;
   double                  adx_prev_3;
   double                  ema20;
   double                  ema50;
   double                  ema20_slope;
   double                  bias_ema50;
   double                  bias_ema200;
   double                  bias_close;
   ENUM_ASG_BIAS           bias;
   ENUM_ASG_MOMENTUM       momentum;
   bool                    bias_short_history;
   int                     signal_bars;
   int                     bias_bars;
   bool                    oscillators_ready;
   double                  rsi;
   double                  rsi_prev;
   double                  bb_mid;
   double                  bb_upper;
   double                  bb_lower;
   double                  bb_mid_prev;
   double                  bb_upper_prev;
   double                  bb_lower_prev;
   double                  bb_width_atr;
   double                  bb_width_prev_atr;

   MqlRates                rates[];
   MqlRates                bias_rates[];
   double                  ema20_series[];
   double                  ema50_series[];
   double                  atr_series[];
   double                  adx_series[];

                        CSignalContext(void) { Clear(); }

   void                    Clear(void)
     {
      ready              = false;
      error              = "";
      symbol             = "";
      canonical          = "";
      symbol_class       = ASG_CLASS_OTHER;
      signal_tf          = PERIOD_CURRENT;
      bias_tf            = PERIOD_CURRENT;
      server_time        = 0;
      utc_time           = 0;
      session            = ASG_SESSION_ROLLOVER;
      rollover_risk      = false;
      digits             = 0;
      point              = 0.0;
      bid                = 0.0;
      ask                = 0.0;
      spread_price       = 0.0;
      spread_points      = 0;
      atr                = 0.0;
      atr_ratio          = 1.0;
      adx                = 0.0;
      adx_bias           = 0.0;
      adx_max_10         = 0.0;
      adx_prev_3         = 0.0;
      ema20              = 0.0;
      ema50              = 0.0;
      ema20_slope        = 0.0;
      bias_ema50         = 0.0;
      bias_ema200        = 0.0;
      bias_close         = 0.0;
      bias               = ASG_BIAS_UNCERTAIN;
      momentum           = ASG_MOMENTUM_UNCERTAIN;
      bias_short_history = true;
      signal_bars        = 0;
      bias_bars          = 0;
      oscillators_ready  = false;
      rsi                = 0.0;
      rsi_prev           = 0.0;
      bb_mid             = 0.0;
      bb_upper           = 0.0;
      bb_lower           = 0.0;
      bb_mid_prev        = 0.0;
      bb_upper_prev      = 0.0;
      bb_lower_prev      = 0.0;
      bb_width_atr       = 0.0;
      bb_width_prev_atr  = 0.0;
      ArrayResize(rates, 0);
      ArrayResize(bias_rates, 0);
      ArrayResize(ema20_series, 0);
      ArrayResize(ema50_series, 0);
      ArrayResize(atr_series, 0);
      ArrayResize(adx_series, 0);
     }

   int                     LastIndex(void) const { return ArraySize(rates) - 1; }
   int                     ClosedIndex(void) const { return ArraySize(rates) - 1; }

   double                  BarRange(const int shift) const
     {
      int index = ClosedIndex() - (shift - 1);
      if(index < 0 || index >= ArraySize(rates))
         return 0.0;
      return rates[index].high - rates[index].low;
     }

   MqlRates                Bar(const int shift) const
     {
      MqlRates empty;
      empty.time = 0;
      empty.open = 0.0;
      empty.high = 0.0;
      empty.low = 0.0;
      empty.close = 0.0;
      empty.tick_volume = 0;
      empty.spread = 0;
      empty.real_volume = 0;
      int index = ClosedIndex() - (shift - 1);
      if(index < 0 || index >= ArraySize(rates))
         return empty;
      return rates[index];
     }

   double                  Ema20At(const int shift) const
     {
      int index = ClosedIndex() - (shift - 1);
      if(index < 0 || index >= ArraySize(ema20_series))
         return 0.0;
      return ema20_series[index];
     }

   double                  Ema50At(const int shift) const
     {
      int index = ClosedIndex() - (shift - 1);
      if(index < 0 || index >= ArraySize(ema50_series))
         return 0.0;
      return ema50_series[index];
     }

   double                  AtrAt(const int shift) const
     {
      int index = ClosedIndex() - (shift - 1);
      if(index < 0 || index >= ArraySize(atr_series))
         return 0.0;
      return atr_series[index];
     }

   bool                    Build(CMarketLayer *market)
     {
      Clear();
      if(market == NULL || !market->IsInitialized())
        {
         error = "Market layer is not initialized";
         return false;
        }
      CIndicatorPool *pool = market->Indicators();
      if(pool == NULL || !market->IsIndicatorsReady())
        {
         error = "Indicators are not ready";
         return false;
        }

      SResolvedSymbol resolved;
      market->GetResolved(resolved);
      SSymbolContext symbol_context;
      market->GetContext(symbol_context);
      STimeSnapshot time_snapshot;
      market->GetTimeSnapshot(time_snapshot);
      if(!resolved.valid || !symbol_context.valid)
        {
         error = "Symbol context is not valid";
         return false;
        }

      symbol         = resolved.broker_symbol;
      canonical      = resolved.canonical;
      symbol_class   = symbol_context.symbol_class;
      signal_tf      = market->ChartTimeframe();
      bias_tf        = market->BiasTimeframe();
      server_time    = time_snapshot.server_time;
      utc_time       = time_snapshot.utc_time;
      session        = time_snapshot.session;
      rollover_risk  = time_snapshot.rollover_risk;
      digits         = symbol_context.digits;
      point          = symbol_context.point;
      bid            = symbol_context.bid;
      ask            = symbol_context.ask;
      spread_price   = symbol_context.spread_price;
      spread_points  = symbol_context.spread_points;

      int wanted = 140;
      int copied = CopyRates(symbol, signal_tf, 1, wanted, rates);
      if(copied < 30)
        {
         error = "Signal timeframe history is not ready";
         return false;
        }
      signal_bars = copied;

      int bias_wanted = 40;
      int bias_copied = CopyRates(symbol, bias_tf, 1, bias_wanted, bias_rates);
      bias_bars = bias_copied;
      if(bias_copied < 15)
        {
         error = "Bias timeframe history is not ready";
         return false;
        }
      int bias_history = Bars(symbol, bias_tf);
      bias_short_history = (bias_history < 250);

      int series_count = copied + 1;
      if(!pool->ReadEmaSeries(symbol, signal_tf, 20, 0, series_count, ema20_series))
        {
         error = "EMA20 series unavailable";
         return false;
        }
      if(!pool->ReadEmaSeries(symbol, signal_tf, 50, 0, series_count, ema50_series))
        {
         error = "EMA50 series unavailable";
         return false;
        }
      if(!pool->ReadAtrSeries(symbol, signal_tf, 14, 0, series_count, atr_series))
        {
         error = "ATR series unavailable";
         return false;
        }
      int adx_count = 20;
      if(!pool->ReadAdxSeries(symbol, signal_tf, 14, 0, adx_count, adx_series))
        {
         error = "ADX series unavailable";
         return false;
        }

      int ema20_count = ArraySize(ema20_series);
      int ema50_count = ArraySize(ema50_series);
      int atr_count = ArraySize(atr_series);
      if(ema20_count < copied + 1 || ema50_count < copied + 1 || atr_count < copied + 1)
        {
         error = "Indicator series length mismatch";
         return false;
        }

      int closed = copied - 1;
      atr = atr_series[closed];
      if(atr <= 0.0)
        {
         error = "ATR is not positive";
         return false;
        }
      ema20 = ema20_series[closed];
      ema50 = ema50_series[closed];
      ema20_slope = ema20_series[closed] - ema20_series[closed - 3];

      double atr_sum = 0.0;
      int atr_samples = 0;
      for(int i = closed - 1; i >= 0 && atr_samples < 50; i--)
        {
         if(atr_series[i] > 0.0)
           {
            atr_sum += atr_series[i];
            atr_samples++;
           }
        }
      double atr_average = (atr_samples > 0) ? atr_sum / atr_samples : atr;
      atr_ratio = (atr_average > 0.0) ? atr / atr_average : 1.0;

      adx = adx_series[adx_count - 2];
      adx_prev_3 = adx_series[adx_count - 5];
      double adx_bias_value = 0.0;
      if(pool->ReadAdx(symbol, bias_tf, 14, 1, adx_bias_value))
         adx_bias = adx_bias_value;
      adx_max_10 = adx;
      for(int j = 2; j <= 10; j++)
        {
         int index = adx_count - 1 - j;
         if(index >= 0 && adx_series[index] > adx_max_10)
            adx_max_10 = adx_series[index];
        }

      double bias_ema50_value = 0.0;
      double bias_ema200_value = 0.0;
      double bias_close_value = 0.0;
      int bias_rates_count = ArraySize(bias_rates);
      bias_close_value = bias_rates[bias_rates_count - 1].close;
      bias_close = bias_close_value;
      if(bias_history < 60)
        {
         bias_ema50 = 0.0;
         bias_ema200 = 0.0;
         bias = ASG_BIAS_UNCERTAIN;
        }
      else if(bias_short_history)
        {
         if(!pool->ReadEma(symbol, bias_tf, 20, 1, bias_ema50_value) ||
            !pool->ReadEma(symbol, bias_tf, 50, 1, bias_ema200_value))
           {
            error = "Bias EMAs unavailable";
            return false;
           }
         bias_ema50 = bias_ema50_value;
         bias_ema200 = bias_ema200_value;
         if(bias_ema50 > bias_ema200 && bias_close > bias_ema200)
            bias = ASG_BIAS_BULLISH;
         else if(bias_ema50 < bias_ema200 && bias_close < bias_ema200)
            bias = ASG_BIAS_BEARISH;
         else
            bias = ASG_BIAS_UNCERTAIN;
        }
      else
        {
         if(!pool->ReadEma(symbol, bias_tf, 50, 1, bias_ema50_value) ||
            !pool->ReadEma(symbol, bias_tf, 200, 1, bias_ema200_value))
           {
            error = "Bias EMAs unavailable";
            return false;
           }
         bias_ema50 = bias_ema50_value;
         bias_ema200 = bias_ema200_value;
         if(bias_ema50 > bias_ema200 && bias_close > bias_ema200)
            bias = ASG_BIAS_BULLISH;
         else if(bias_ema50 < bias_ema200 && bias_close < bias_ema200)
            bias = ASG_BIAS_BEARISH;
         else
            bias = ASG_BIAS_UNCERTAIN;
        }

      double rsi_now = 0.0;
      double rsi_before = 0.0;
      double mid_now = 0.0;
      double upper_now = 0.0;
      double lower_now = 0.0;
      double mid_before = 0.0;
      double upper_before = 0.0;
      double lower_before = 0.0;
      double mid_six = 0.0;
      double upper_six = 0.0;
      double lower_six = 0.0;
      if(pool->ReadRsi(symbol, signal_tf, 14, 1, rsi_now) &&
         pool->ReadRsi(symbol, signal_tf, 14, 2, rsi_before) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 0, 1, mid_now) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 1, 1, upper_now) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 2, 1, lower_now) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 0, 2, mid_before) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 1, 2, upper_before) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 2, 2, lower_before) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 0, 6, mid_six) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 1, 6, upper_six) &&
         pool->ReadBands(symbol, signal_tf, 20, 2.0, 2, 6, lower_six))
        {
         rsi = rsi_now;
         rsi_prev = rsi_before;
         bb_mid = mid_now;
         bb_upper = upper_now;
         bb_lower = lower_now;
         bb_mid_prev = mid_before;
         bb_upper_prev = upper_before;
         bb_lower_prev = lower_before;
         bb_width_atr = (upper_now - lower_now) / atr;
         bb_width_prev_atr = (upper_six - lower_six) / atr;
         oscillators_ready = true;
        }

      double slope_atr = (atr > 0.0) ? ema20_slope / atr : 0.0;
      int last_closed = copied - 1;
      double last_close = rates[last_closed].close;
      if(last_close > ema20 && slope_atr > 0.10)
         momentum = ASG_MOMENTUM_UP;
      else if(last_close < ema20 && slope_atr < -0.10)
         momentum = ASG_MOMENTUM_DOWN;
      else
         momentum = ASG_MOMENTUM_UNCERTAIN;

      ready = true;
      error = "";
      return true;
     }
  };

#endif // ASG_SIGNAL_CONTEXT_MQH
