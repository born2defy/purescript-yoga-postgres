module Periodic where

import Prelude 
import Data.Array.NonEmpty (NonEmptyArray)
import Data.Variant (Variant, case_, default, inj, match, on)
import Misc (spaces, toNumber, unsafeFromArray, (./.))
import Type.Proxy (Proxy(..))

-- Variants
-- | Constructors
perYear :: ∀ a v. a -> Variant (perYear :: a | v)
perYear = inj $ Proxy @"perYear"

perQuarter :: ∀ a v. a -> Variant (perQuarter :: a | v)
perQuarter = inj $ Proxy @"perQuarter"

perMonth :: ∀ a v. a -> Variant (perMonth :: a | v)
perMonth = inj $ Proxy @"perMonth"

perWeek :: ∀ a v. a -> Variant (perWeek :: a | v)
perWeek = inj $ Proxy @"perWeek"

biWeekly :: ∀ a v. a -> Variant (biWeekly :: a | v)
biWeekly = inj $ Proxy @"biWeekly"

semiMonthly :: ∀ a v. a -> Variant (semiMonthly :: a | v)
semiMonthly = inj $ Proxy @"semiMonthly"

perHour :: ∀ a v. a -> Variant (perHour :: a | v)
perHour = inj $ Proxy @"perHour"

hoursPerWeek :: ∀ a v. a -> Variant (hoursPerWeek :: a | v)
hoursPerWeek = inj $ Proxy @"hoursPerWeek"

percentOfPurchasePrice :: ∀ a v. a -> Variant (percentOfPurchasePrice :: a | v)
percentOfPurchasePrice = inj $ Proxy @"percentOfPurchasePrice"

percentOfLoanAmount :: ∀ a v. a -> Variant (percentOfLoanAmount :: a | v)
percentOfLoanAmount = inj $ Proxy @"percentOfLoanAmount"

amount :: ∀ a v. a -> Variant (amount :: a | v)
amount = inj $ Proxy @"amount"

monthsOfHOA :: ∀ a v. a -> Variant (monthsOfHOA :: a | v)
monthsOfHOA = inj $ Proxy @"monthsOfHOA"

-- | Case Matching
onPerYear :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (perYear :: a | r) -> b
onPerYear = on $ Proxy @"perYear"

onPerQuarter :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (perQuarter :: a | r) -> b
onPerQuarter = on $ Proxy @"perQuarter"

onPerMonth :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (perMonth :: a | r) -> b
onPerMonth = on $ Proxy @"perMonth"

onPerWeek :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (perWeek :: a | r) -> b
onPerWeek = on $ Proxy @"perWeek"

onBiWeekly :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (biWeekly :: a | r) -> b
onBiWeekly = on $ Proxy @"biWeekly"

onSemiMonthly :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (semiMonthly :: a | r) -> b
onSemiMonthly = on $ Proxy @"semiMonthly"

onPerHour :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (perHour :: a | r) -> b
onPerHour = on $ Proxy @"perHour"

onHoursPerWeek :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (hoursPerWeek :: a | r) -> b
onHoursPerWeek = on $ Proxy @"hoursPerWeek"

onPercentOfPurchasePrice :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (percentOfPurchasePrice :: a | r) -> b
onPercentOfPurchasePrice = on $ Proxy @"percentOfPurchasePrice"

onPercentOfLoanAmount :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (percentOfLoanAmount :: a | r) -> b
onPercentOfLoanAmount = on $ Proxy @"percentOfLoanAmount"

onAmount :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (amount :: a | r) -> b
onAmount = on $ Proxy @"amount"

onMonthsOfHOA :: ∀ a b r. (a -> b) -> (Variant r -> b) -> Variant (monthsOfHOA :: a | r) -> b
onMonthsOfHOA = on $ Proxy @"monthsOfHOA"

-- | Pretty Printing
printPerYear :: ∀ r. (Variant r -> String) -> Variant (perYear :: Number | r) -> String
printPerYear = onPerYear (append "PerYear " <<< show)

printPerQuarter :: ∀ r. (Variant r -> String) -> Variant (perQuarter :: Number | r) -> String
printPerQuarter = onPerQuarter (append "PerQuarter " <<< show)

printPerMonth :: ∀ r. (Variant r -> String) -> Variant (perMonth :: Number | r) -> String
printPerMonth = onPerMonth (append "PerMonth " <<< show)

printPerWeek :: ∀ r. (Variant r -> String) -> Variant (perWeek:: Number | r) -> String
printPerWeek = onPerWeek (append "PerWeek " <<< show)

printBiWeekly :: ∀ r. (Variant r -> String) -> Variant (biWeekly :: Number | r) -> String
printBiWeekly = onBiWeekly (append "BiWeekly " <<< show)

printSemiMonthly :: ∀ r. (Variant r -> String) -> Variant (semiMonthly :: Number | r) -> String
printSemiMonthly = onSemiMonthly (append "SemiMonthly " <<< show)

printPerHour :: ∀ r. (Variant r -> String) -> Variant (perHour :: HourlyIncome | r) -> String
printPerHour = onPerHour (append "PerHour " <<< printHourlyIncome)

printHourlyIncome :: HourlyIncome -> String
printHourlyIncome r = spaces ["(PayPerHour:",show r.payPerHour,"HoursPerWeek:",show r.hoursPerWeek] <> ")"

printPercentOfPurchasePrice :: ∀ r. (Variant r -> String) -> Variant (percentOfPurchasePrice :: Number | r) -> String
printPercentOfPurchasePrice = onPercentOfPurchasePrice (append "PercentOfPurchasePrice " <<< show)

printPercentOfLoanAmount :: ∀ r. (Variant r -> String) -> Variant (percentOfLoanAmount  :: Number | r) -> String
printPercentOfLoanAmount = onPercentOfLoanAmount (append "PercentOfLoanAmount  " <<< show)

printAmount :: ∀ r. (Variant r -> String) -> Variant (amount  :: Number | r) -> String
printAmount = onAmount (append "Amount  " <<< show)

printMonthsOfHOA :: ∀ r. (Variant r -> String) -> Variant (monthsOfHOA  :: Number | r) -> String
printMonthsOfHOA = onMonthsOfHOA (append "MonthsOfHOA  " <<< show)

printIncomePerPeriod :: IncomePerPeriod -> String
printIncomePerPeriod = 
  case_
    # printPerYear
    # printPerQuarter
    # printPerMonth
    # printPerWeek
    # printPerHour
    # printBiWeekly
    # printSemiMonthly

-- | Convert to Monthly Amounts
perMonthToMonthly :: ∀ r. (Variant r -> Number) -> Variant (perMonth :: Number| r) -> Number
perMonthToMonthly = onPerMonth toNumber

perQuarterToMonthly :: ∀ r. (Variant r -> Number) -> Variant (perQuarter :: Number | r) -> Number
perQuarterToMonthly = onPerQuarter \x -> toNumber x / 3.0

perHourToMonthly :: ∀ r. (Variant r -> Number) -> Variant (perHour :: HourlyIncome | r) -> Number
perHourToMonthly = onPerHour \r -> toNumber r.payPerHour * toNumber r.hoursPerWeek * 52.0 / 12.0

perYearToMonthly :: ∀ r. (Variant r -> Number) -> Variant (perYear :: Number | r) -> Number
perYearToMonthly = onPerYear \x -> toNumber x / 12.0

perWeekToMonthly :: ∀ r. (Variant r -> Number) -> Variant (perWeek :: Number | r) -> Number
perWeekToMonthly = onPerWeek \x -> toNumber x * 52.0 / 12.0

biWeeklyToMonthly :: ∀ r. (Variant r -> Number) -> Variant (biWeekly :: Number | r) -> Number
biWeeklyToMonthly = onBiWeekly \x -> toNumber x * 26.0 / 12.0

semiMonthlyToMonthly :: ∀ r. (Variant r -> Number) -> Variant (semiMonthly :: Number | r) -> Number
semiMonthlyToMonthly = onSemiMonthly \x -> toNumber x * 24.0 / 12.0

percentOfPurchasePriceToMonthly :: ∀ r. Number -> (Variant r -> Number) -> Variant (percentOfPurchasePrice :: Number | r) -> Number
percentOfPurchasePriceToMonthly purchasePrice = onPercentOfPurchasePrice \x ->  toNumber x / 100.0 * purchasePrice / 12.0

-- | Convert to Dollar Amount
amountToAmount :: ∀ r a. (Variant r -> a) -> Variant (amount :: a | r) -> a
amountToAmount = onAmount \x -> x

percentOfPurchasePriceToAmount :: ∀ r. Number -> (Variant r -> Number) -> Variant (percentOfPurchasePrice :: Number | r) -> Number
percentOfPurchasePriceToAmount purchasePrice = onPercentOfPurchasePrice \x -> toNumber x / 100.0 * purchasePrice

percentOfLoanAmountToAmount :: ∀ r. Number -> (Variant r -> Number) -> Variant (percentOfLoanAmount :: Number | r) -> Number
percentOfLoanAmountToAmount loanAmount = onPercentOfLoanAmount \x -> toNumber x / 100.0 * loanAmount

monthsOfHOAToAmount :: ∀ r. Number -> (Variant r -> Number) -> Variant (monthsOfHOA :: Number | r) -> Number
monthsOfHOAToAmount hoaFee = onMonthsOfHOA \x -> toNumber x * hoaFee

-- | Derive values
deriveAmount :: ∀ r. Number -> Variant (amount :: Number | r)
deriveAmount = amount

derivePercentOfPurchasePrice :: ∀ r. Number -> Number -> Variant (percentOfPurchasePrice :: Number | r)
derivePercentOfPurchasePrice amt purchasePrice = percentOfPurchasePrice (amt ./. purchasePrice * 100.0)

derivePercentOfLoanAmount :: ∀ r. Number -> Number -> Variant (percentOfLoanAmount :: Number | r)
derivePercentOfLoanAmount amt loanAmount = percentOfLoanAmount (amt ./. loanAmount * 100.0)

deriveMonthsOfHOA :: ∀ r. Number -> Number -> Variant (monthsOfHOA :: Number | r)
deriveMonthsOfHOA amt hoaFee = monthsOfHOA (amt ./. hoaFee)

type DerivePeriodicAmount 
  = Variant
      ( perYear :: Number
      , perQuarter :: Number
      , perMonth :: Number 
      )

periodicAmountToMonthly :: DerivePeriodicAmount -> Number
periodicAmountToMonthly = match
  { perYear: \x -> toNumber x /12.0 
  , perQuarter: \x -> toNumber x /3.0  
  , perMonth: toNumber
  }

-- | Income 
type IncomePerPeriod 
  = Variant
      ( perYear :: Number
      , perQuarter :: Number
      , perMonth :: Number
      , perWeek :: Number
      , perHour :: HourlyIncome
      , biWeekly :: Number
      , semiMonthly :: Number 
      )

type HourlyIncome
   = { payPerHour :: Number 
     , hoursPerWeek :: Number 
     }

getMonthlyIncome :: IncomePerPeriod -> Number
getMonthlyIncome = 
  case_
    # perYearToMonthly
    # perQuarterToMonthly
    # perMonthToMonthly
    # perWeekToMonthly
    # biWeeklyToMonthly
    # semiMonthlyToMonthly
    # perHourToMonthly
    
updateHoursPerWeek :: IncomePerPeriod -> Number -> Number 
updateHoursPerWeek incomePerPeriod previous
  = default previous
    # onPerHour _.hoursPerWeek
    $ incomePerPeriod

deriveIncomePerPeriod :: Number -> Number -> NonEmptyArray IncomePerPeriod
deriveIncomePerPeriod monthlyIncome hrsPerWeek = unsafeFromArray
  [ perYear (monthlyIncome * 12.0)
  , perMonth monthlyIncome
  , perWeek (monthlyIncome * 12.0 / 52.0)
  , biWeekly (monthlyIncome * 12.0 / 26.0)
  , perQuarter (monthlyIncome * 4.0)
  , semiMonthly (monthlyIncome / 2.0)
  , perHour 
      { payPerHour: 
          monthlyIncome * 12.0
          /  52.0 
         ./. hrsPerWeek
      , hoursPerWeek: hrsPerWeek
      }
  ]