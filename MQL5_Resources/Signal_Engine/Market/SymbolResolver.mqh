//+------------------------------------------------------------------+
//| SymbolResolver.mqh                                                |
//| Broker-neutral symbol classification and specification snapshot   |
//+------------------------------------------------------------------+
#ifndef ASG_SYMBOL_RESOLVER_MQH
#define ASG_SYMBOL_RESOLVER_MQH

#include "../Core/Types.mqh"
#include "../Core/Logger.mqh"

class CSymbolResolver
  {
private:
   static string           UpperTrimmed(const string value)
     {
      string text = value;
      StringTrimLeft(text);
      StringTrimRight(text);
      StringToUpper(text);
      return text;
     }

   static string           AlnumUpper(const string value)
     {
      string upper = value;
      StringToUpper(upper);
      string result = "";
      int length = StringLen(upper);
      for(int i = 0; i < length; i++)
        {
         ushort character = StringGetCharacter(upper, i);
         if((character >= 'A' && character <= 'Z') || (character >= '0' && character <= '9'))
            result += ShortToString(character);
        }
      return result;
     }

   static bool             IsCurrency(const string code)
     {
      if(StringLen(code) != 3)
         return false;
      const string list = "|USD|EUR|GBP|JPY|CHF|AUD|NZD|CAD|CNY|HKD|SGD|SEK|NOK|DKK|ZAR|MXN|TRY|PLN|HUF|CZK|INR|THB|KRW|BRL|";
      return (StringFind(list, "|" + code + "|") >= 0);
     }

   static bool             MatchIndex(const string work, string &canonical, string &prefix, string &suffix)
     {
      string keywords[20] =
        {
         "USTEC", "NASDAQ", "NAS100", "US100", "NDX",
         "US30", "DOW30", "DJ30",
         "US500", "SPX500", "SPX",
         "GER40", "DAX40", "DE40", "DAX",
         "UK100", "FTSE100", "FTSE",
         "JP225", "NIKKEI"
        };
      string names[20] =
        {
         "USTEC", "USTEC", "USTEC", "USTEC", "USTEC",
         "US30", "US30", "US30",
         "US500", "US500", "US500",
         "GER40", "GER40", "GER40", "GER40",
         "UK100", "UK100", "UK100",
         "JP225", "JP225"
        };

      for(int i = 0; i < ArraySize(keywords); i++)
        {
         int position = StringFind(work, keywords[i]);
         if(position >= 0)
           {
            canonical = names[i];
            prefix = StringSubstr(work, 0, position);
            suffix = StringSubstr(work, position + StringLen(keywords[i]));
            return true;
           }
        }
      return false;
     }

public:
   static ENUM_ASG_SYMBOL_CLASS ClassFromIndex(const int index)
     {
      if(index == ASG_CLASS_FOREX)
         return ASG_CLASS_FOREX;
      if(index == ASG_CLASS_METAL)
         return ASG_CLASS_METAL;
      if(index == ASG_CLASS_INDEX)
         return ASG_CLASS_INDEX;
      if(index == ASG_CLASS_CRYPTO)
         return ASG_CLASS_CRYPTO;
      return ASG_CLASS_OTHER;
     }

   static string           ClassName(const ENUM_ASG_SYMBOL_CLASS symbol_class)
     {
      if(symbol_class == ASG_CLASS_FOREX)
         return "FOREX";
      if(symbol_class == ASG_CLASS_METAL)
         return "METAL";
      if(symbol_class == ASG_CLASS_INDEX)
         return "INDEX";
      if(symbol_class == ASG_CLASS_CRYPTO)
         return "CRYPTO";
      return "OTHER";
     }

   static void             AnalyzeName(const string symbol, SResolvedSymbol &resolved)
     {
      string work = AlnumUpper(symbol);
      resolved.canonical       = work;
      resolved.prefix          = "";
      resolved.suffix          = "";
      resolved.base_currency   = "";
      resolved.profit_currency = "";
      resolved.symbol_class    = ASG_CLASS_OTHER;

      string metals[4] = {"XAU", "XAG", "XPT", "XPD"};
      for(int i = 0; i < ArraySize(metals); i++)
        {
         int position = StringFind(work, metals[i]);
         if(position >= 0)
           {
            resolved.symbol_class  = ASG_CLASS_METAL;
            resolved.base_currency = metals[i];
            string quote = StringSubstr(work, position + 3, 3);
            if(!IsCurrency(quote))
               quote = "USD";
            resolved.profit_currency = quote;
            resolved.canonical = metals[i] + quote;
            resolved.prefix = StringSubstr(work, 0, position);
            resolved.suffix = StringSubstr(work, position + 3 + StringLen(quote));
            return;
           }
        }

      string metal_words[2] = {"GOLD", "SILVER"};
      string metal_names[2] = {"XAUUSD", "XAGUSD"};
      for(int i = 0; i < ArraySize(metal_words); i++)
        {
         int position = StringFind(work, metal_words[i]);
         if(position >= 0)
           {
            resolved.symbol_class    = ASG_CLASS_METAL;
            resolved.canonical       = metal_names[i];
            resolved.base_currency   = StringSubstr(metal_names[i], 0, 3);
            resolved.profit_currency = "USD";
            resolved.prefix          = StringSubstr(work, 0, position);
            resolved.suffix          = StringSubstr(work, position + StringLen(metal_words[i]));
            return;
           }
        }

      string index_canonical = "";
      string index_prefix = "";
      string index_suffix = "";
      if(MatchIndex(work, index_canonical, index_prefix, index_suffix))
        {
         resolved.symbol_class = ASG_CLASS_INDEX;
         resolved.canonical    = index_canonical;
         resolved.prefix       = index_prefix;
         resolved.suffix       = index_suffix;
         return;
        }

      string crypto_bases[8] = {"BTC", "ETH", "XRP", "SOL", "ADA", "DOGE", "LTC", "BNB"};
      for(int i = 0; i < ArraySize(crypto_bases); i++)
        {
         int position = StringFind(work, crypto_bases[i]);
         if(position >= 0)
           {
            string base = crypto_bases[i];
            string quote = "USD";
            int quote_length = 0;
            string after = StringSubstr(work, position + StringLen(base), 4);
            if(after == "USDT" || after == "USDC")
              {
               quote = "USD";
               quote_length = 4;
              }
            else
              {
               string candidate = StringSubstr(after, 0, 3);
               if(IsCurrency(candidate))
                 {
                  quote = candidate;
                  quote_length = 3;
                 }
              }
            resolved.symbol_class    = ASG_CLASS_CRYPTO;
            resolved.canonical       = base + quote;
            resolved.base_currency   = base;
            resolved.profit_currency = quote;
            resolved.prefix          = StringSubstr(work, 0, position);
            resolved.suffix          = StringSubstr(work, position + StringLen(base) + quote_length);
            return;
           }
        }

      int length = StringLen(work);
      for(int position = 0; position <= length - 6; position++)
        {
         string base = StringSubstr(work, position, 3);
         string quote = StringSubstr(work, position + 3, 3);
         if(IsCurrency(base) && IsCurrency(quote))
           {
            resolved.symbol_class    = ASG_CLASS_FOREX;
            resolved.canonical       = base + quote;
            resolved.base_currency   = base;
            resolved.profit_currency = quote;
            resolved.prefix          = StringSubstr(work, 0, position);
            resolved.suffix          = StringSubstr(work, position + 6);
            return;
           }
        }
     }

   static string           MapOverrideForCanonical(const string override_map, const string canonical)
     {
      if(StringLen(override_map) == 0)
         return "";
      string parts[];
      int count = StringSplit(override_map, ',', parts);
      for(int i = 0; i < count; i++)
        {
         string item = parts[i];
         StringTrimLeft(item);
         StringTrimRight(item);
         if(item == "")
            continue;
         int separator = StringFind(item, "=");
         if(separator <= 0)
            continue;
         string key = StringSubstr(item, 0, separator);
         string value = StringSubstr(item, separator + 1);
         StringTrimLeft(key);
         StringTrimRight(key);
         StringTrimLeft(value);
         StringTrimRight(value);
         StringToUpper(key);
         if(key == canonical && StringLen(value) > 0)
            return value;
        }
      return "";
     }

   static SResolvedSymbol Resolve(const string chart_symbol, const string override_map, CLogger *logger)
     {
      SResolvedSymbol resolved;
      resolved.valid               = false;
      resolved.requested_symbol    = chart_symbol;
      resolved.broker_symbol       = chart_symbol;
      resolved.canonical           = "";
      resolved.prefix              = "";
      resolved.suffix              = "";
      resolved.base_currency       = "";
      resolved.profit_currency     = "";
      resolved.symbol_class        = ASG_CLASS_OTHER;
      resolved.digits              = 0;
      resolved.point               = 0.0;
      resolved.tick_size           = 0.0;
      resolved.tick_value          = 0.0;
      resolved.contract_size       = 0.0;
      resolved.volume_min          = 0.0;
      resolved.volume_max          = 0.0;
      resolved.volume_step         = 0.0;
      resolved.stops_level_points  = 0;
      resolved.freeze_level_points = 0;
      resolved.trade_mode          = 0;
      resolved.trade_disabled      = false;
      resolved.override_applied    = false;
      resolved.error               = "";
      resolved.warning             = "";

      string chart_upper = UpperTrimmed(chart_symbol);
      AnalyzeName(chart_upper, resolved);
      string mapped = MapOverrideForCanonical(override_map, resolved.canonical);
      string target = chart_upper;
      if(mapped != "")
        {
         string mapped_upper = UpperTrimmed(mapped);
         if(SymbolSelect(mapped_upper, true))
           {
            target = mapped_upper;
            resolved.override_applied = true;
            if(logger != NULL)
               logger->Info(StringFormat("Symbol override applied: %s -> %s", chart_upper, target));
           }
         else
           {
            resolved.warning = "Symbol override not found; chart symbol used";
            if(logger != NULL)
               logger->Warn(StringFormat("Symbol override %s not found; using %s", mapped_upper, chart_upper));
           }
        }

      if(!SymbolSelect(target, true))
        {
         resolved.error = "Symbol is not available at broker";
         resolved.broker_symbol = chart_upper;
         if(logger != NULL)
            logger->Error(StringFormat("Symbol %s is not available at broker", target));
         return resolved;
        }

      SResolvedSymbol detected;
      AnalyzeName(target, detected);
      detected.valid               = true;
      detected.requested_symbol    = chart_symbol;
      detected.broker_symbol       = target;
      detected.override_applied    = resolved.override_applied;
      detected.warning             = resolved.warning;
      detected.error               = "";
      detected.symbol_class        = detected.symbol_class;
      detected.digits              = (int)SymbolInfoInteger(target, SYMBOL_DIGITS);
      detected.point               = SymbolInfoDouble(target, SYMBOL_POINT);
      detected.tick_size           = SymbolInfoDouble(target, SYMBOL_TRADE_TICK_SIZE);
      if(detected.tick_size <= 0.0)
         detected.tick_size = detected.point;
      detected.tick_value          = SymbolInfoDouble(target, SYMBOL_TRADE_TICK_VALUE);
      if(detected.tick_value <= 0.0)
         detected.tick_value = SymbolInfoDouble(target, SYMBOL_TRADE_TICK_VALUE_PROFIT);
      detected.contract_size       = SymbolInfoDouble(target, SYMBOL_TRADE_CONTRACT_SIZE);
      detected.volume_min          = SymbolInfoDouble(target, SYMBOL_VOLUME_MIN);
      detected.volume_max          = SymbolInfoDouble(target, SYMBOL_VOLUME_MAX);
      detected.volume_step         = SymbolInfoDouble(target, SYMBOL_VOLUME_STEP);
      detected.stops_level_points  = (int)SymbolInfoInteger(target, SYMBOL_TRADE_STOPS_LEVEL);
      detected.freeze_level_points = (int)SymbolInfoInteger(target, SYMBOL_TRADE_FREEZE_LEVEL);
      detected.trade_mode          = SymbolInfoInteger(target, SYMBOL_TRADE_MODE);
      detected.trade_disabled      = (detected.trade_mode != SYMBOL_TRADE_MODE_FULL);

      string broker_base = SymbolInfoString(target, SYMBOL_CURRENCY_BASE);
      string broker_profit = SymbolInfoString(target, SYMBOL_CURRENCY_PROFIT);
      if(StringLen(broker_base) > 0)
         detected.base_currency = broker_base;
      if(StringLen(broker_profit) > 0)
         detected.profit_currency = broker_profit;

      if(detected.symbol_class == ASG_CLASS_OTHER)
         detected.warning = AppendWarning(detected.warning, "Unrecognized symbol class; generic handling");
      if(detected.trade_disabled)
         detected.warning = AppendWarning(detected.warning, "Trading is restricted for this symbol");
      if(detected.point <= 0.0 || detected.tick_size <= 0.0)
        {
         detected.valid = false;
         detected.error = "Symbol specification is incomplete";
         if(logger != NULL)
            logger->Error(StringFormat("Symbol %s has incomplete specification", target));
         return detected;
        }

      if(logger != NULL)
        {
         logger->Info(StringFormat("Symbol %s -> %s [%s]", chart_upper, target,
                                   ClassName(detected.symbol_class)));
         if(StringLen(detected.warning) > 0)
            logger->Warn(detected.warning);
        }
      return detected;
     }

   static string           AppendWarning(const string existing, const string warning)
     {
      if(StringLen(existing) == 0)
         return warning;
      return existing + "; " + warning;
     }

   static string           FindReferenceForexSymbol(const SResolvedSymbol &chart_symbol)
     {
      if(chart_symbol.valid && chart_symbol.symbol_class == ASG_CLASS_FOREX)
         return chart_symbol.broker_symbol;

      SResolvedSymbol temp;
      string direct = "EURUSD";
      if(SymbolSelect(direct, false))
         return direct;

      int total = SymbolsTotal(true);
      for(int i = 0; i < total; i++)
        {
         string name = SymbolName(i, true);
         AnalyzeName(name, temp);
         if(temp.canonical == "EURUSD")
            return name;
        }
      total = SymbolsTotal(false);
      for(int i = 0; i < total; i++)
        {
         string name = SymbolName(i, false);
         if(name == chart_symbol.broker_symbol)
            continue;
         AnalyzeName(name, temp);
         if(temp.canonical == "EURUSD")
            return name;
        }
      return "";
     }
  };

#endif // ASG_SYMBOL_RESOLVER_MQH
