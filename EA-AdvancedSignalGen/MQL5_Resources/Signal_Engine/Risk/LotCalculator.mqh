//+------------------------------------------------------------------+
//| LotCalculator.mqh                                                 |
//| Position size from risk percent using broker profit/margin API    |
//+------------------------------------------------------------------+
#ifndef ASG_LOT_CALCULATOR_MQH
#define ASG_LOT_CALCULATOR_MQH

#include "../Core/Types.mqh"
#include "../Core/Defines.mqh"

struct SLotResult
  {
   bool                    valid;
   bool                    below_min;
   double                  lots;
   double                  raw_lots;
   double                  risk_money;
   double                  loss_per_lot;
   double                  commission_per_lot;
   double                  actual_risk_money;
   double                  actual_risk_percent;
   double                  margin_required;
   double                  free_margin;
   string                  warning;
   string                  text;
  };

class CLotCalculator
  {
private:
   static double           NormalizeVolume(const double lots, const double step)
     {
      if(step <= 0.0)
         return lots;
      int digits = 0;
      double probe = step;
      while(probe < 1.0 && digits < 8)
        {
         probe *= 10.0;
         digits++;
        }
      if(digits == 0)
         digits = 2;
      double rounded = MathFloor(lots / step + 1e-9) * step;
      return NormalizeDouble(rounded, digits);
     }

   static double           LossPerLot(const string symbol, const ENUM_ASG_DIRECTION direction,
                                      const double entry, const double sl)
     {
      double profit = 0.0;
      ENUM_ORDER_TYPE type = (direction == ASG_DIRECTION_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      if(OrderCalcProfit(type, symbol, 1.0, entry, sl, profit))
         return MathAbs(profit);

      double tick_size = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_SIZE);
      double tick_value = SymbolInfoDouble(symbol, SYMBOL_TRADE_TICK_VALUE);
      if(tick_size > 0.0 && tick_value > 0.0)
         return MathAbs(entry - sl) / tick_size * tick_value;
      return 0.0;
     }

   static double           MarginFor(const string symbol, const ENUM_ASG_DIRECTION direction,
                                     const double lots, const double price)
     {
      double margin = 0.0;
      ENUM_ORDER_TYPE type = (direction == ASG_DIRECTION_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      if(!OrderCalcMargin(type, symbol, lots, price, margin))
         return 0.0;
      return margin;
     }

public:
   static SLotResult       Calculate(const string symbol, const ENUM_ASG_DIRECTION direction,
                                     const double entry, const double sl,
                                     const double equity, const double risk_percent,
                                     const double commission_per_lot)
     {
      SLotResult result;
      result.valid = false;
      result.below_min = false;
      result.lots = 0.0;
      result.raw_lots = 0.0;
      result.risk_money = 0.0;
      result.loss_per_lot = 0.0;
      result.commission_per_lot = (commission_per_lot > 0.0) ? commission_per_lot : 0.0;
      result.actual_risk_money = 0.0;
      result.actual_risk_percent = 0.0;
      result.margin_required = 0.0;
      result.free_margin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      result.warning = "";
      result.text = "LOT N/A";

      if(direction == ASG_DIRECTION_NONE || entry <= 0.0 || sl <= 0.0 ||
         MathAbs(entry - sl) <= 0.0 || equity <= 0.0 || risk_percent <= 0.0)
        {
         result.warning = "No active signal or invalid risk inputs";
         return result;
        }

      double loss_per_lot = LossPerLot(symbol, direction, entry, sl);
      if(loss_per_lot <= 0.0)
        {
         result.warning = "Broker profit calculation unavailable";
         return result;
        }
      result.loss_per_lot = loss_per_lot + result.commission_per_lot;
      result.risk_money = equity * risk_percent / 100.0;
      result.raw_lots = result.risk_money / result.loss_per_lot;

      double volume_min = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN);
      double volume_max = SymbolInfoDouble(symbol, SYMBOL_VOLUME_MAX);
      double volume_step = SymbolInfoDouble(symbol, SYMBOL_VOLUME_STEP);
      if(volume_min <= 0.0)
         volume_min = 0.01;
      if(volume_step <= 0.0)
         volume_step = volume_min;
      if(volume_max <= 0.0)
         volume_max = volume_min;

      double lots = NormalizeVolume(result.raw_lots, volume_step);
      if(lots < volume_min)
        {
         result.below_min = true;
         result.lots = volume_min;
         result.actual_risk_money = volume_min * result.loss_per_lot;
         result.actual_risk_percent = result.actual_risk_money / equity * 100.0;
         result.margin_required = MarginFor(symbol, direction, volume_min, entry);
         result.warning = "Risk is below minimum lot";
         result.text = StringFormat("BELOW MIN LOT %s  RISK %s (%.2f%%)",
                                    DoubleToString(volume_min, 2),
                                    DoubleToString(result.actual_risk_money, 2),
                                    result.actual_risk_percent);
         return result;
        }
      if(lots > volume_max)
        {
         lots = NormalizeVolume(volume_max, volume_step);
         result.warning = "Volume capped at broker maximum";
        }

      double margin = MarginFor(symbol, direction, lots, entry);
      if(margin > 0.0 && result.free_margin > 0.0 && margin > result.free_margin * 0.9)
        {
         while(lots >= volume_min && margin > result.free_margin * 0.9)
           {
            lots = NormalizeVolume(lots - volume_step, volume_step);
            if(lots <= 0.0)
               break;
            margin = MarginFor(symbol, direction, lots, entry);
           }
         if(lots < volume_min)
           {
            result.below_min = true;
            result.lots = volume_min;
            result.actual_risk_money = volume_min * result.loss_per_lot;
            result.actual_risk_percent = result.actual_risk_money / equity * 100.0;
            result.margin_required = MarginFor(symbol, direction, volume_min, entry);
            result.warning = "Free margin insufficient";
            result.text = StringFormat("LOT N/A  MARGIN %s > FREE %s",
                                       DoubleToString(result.margin_required, 2),
                                       DoubleToString(result.free_margin, 2));
            return result;
           }
         result.warning = "Volume reduced to fit free margin";
        }

      result.valid = true;
      result.lots = lots;
      result.margin_required = MarginFor(symbol, direction, lots, entry);
      result.actual_risk_money = lots * result.loss_per_lot;
      result.actual_risk_percent = result.actual_risk_money / equity * 100.0;
      result.text = StringFormat("%s LOT  RISK %s (%.2f%%)",
                                 DoubleToString(lots, 2),
                                 DoubleToString(result.actual_risk_money, 2),
                                 result.actual_risk_percent);
      return result;
     }
  };

#endif // ASG_LOT_CALCULATOR_MQH
