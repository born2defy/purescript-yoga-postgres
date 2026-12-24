module JSONB where

import Prelude

import Data.Foldable (traverse_)
import Data.Function (on)
import Data.Newtype (class Newtype, unwrap, wrap)
import Effect.Aff (Aff)
import Effect.Class.Console (log)
import Foreign (ForeignError(..), fail)
import Misc (spaces)
import Periodic (IncomePerPeriod, biWeekly, perHour, perMonth, perWeek, perYear, printIncomePerPeriod, semiMonthly)
import Type.Function (type (#))
import Type.Proxy (Proxy(..))
import Yoga.DBTests (dropAndCreateTableIfExists, formatDate)
import Yoga.JSON (class ReadForeign, class WriteForeign, readImpl, writeImpl)
import Yoga.Postgres as PG
import Yoga.Postgres.Schema (class PGTypeName, AutoIncrement, DefaultExpr, PrimaryKey, Q, Table, TimestampTZ, from, insert, runExecute, runQuery, select)

type VariantTable = Table "variants" VariantRows

type VariantRows = 
  ( id :: Int # PrimaryKey # AutoIncrement
  , tag :: String
  , positive :: PositiveInt
  , value :: JSONB IncomePerPeriod
  , created_at :: TimestampTZ # DefaultExpr "now()"
  )

variantsTable :: Proxy VariantTable
variantsTable = Proxy

setupVariantsTable :: PG.Connection -> Aff Unit
setupVariantsTable = dropAndCreateTableIfExists @VariantTable


newtype PositiveInt = Positive Int
  derive (Newtype, Ord, Eq)

instance ReadForeign PositiveInt where
  readImpl json = do
   x :: Int  <- readImpl json
   if x > 0 then pure (wrap x) else fail (ForeignError "Expected a positive int") 

instance WriteForeign PositiveInt where
  writeImpl = writeImpl <<< unwrap

instance PGTypeName PositiveInt where
  pgTypeName _ = "INTEGER"

instance Show PositiveInt where show = show <<< unwrap

newtype JSONB a = JSONB a 
  derive (Newtype)

instance Show a => Show (JSONB a) where show = show <<< unwrap
instance Eq a => Eq (JSONB a) where eq = eq `on` unwrap
instance Ord a => Ord (JSONB a) where compare = compare `on` unwrap

instance ReadForeign a => ReadForeign (JSONB a) where
  readImpl = map wrap <<< readImpl

instance WriteForeign a => WriteForeign (JSONB a) where
  writeImpl = writeImpl <<< unwrap

instance WriteForeign a => PGTypeName (JSONB a) where
  pgTypeName _ = "JSONB"

type State = 
  { tag :: String 
  , positive :: PositiveInt
  , value :: IncomePerPeriod 
  }

insertVariants :: Array State -> PG.Connection -> Aff Unit
insertVariants states conn = traverse_ (flip insertVariant conn) states

insertVariant :: State -> PG.Connection -> Aff Unit
insertVariant state conn = do  
  from variantsTable
    # insert
      { tag: state.tag
      , positive: state.positive
      , value: JSONB state.value
      }
    # runExecute conn {}
    # void

variants :: Array State
variants = 
  [ {tag: "One", positive: Positive 1, value: perMonth 5000.0}
  , {tag: "Two", positive: Positive 2,value: perYear 5000.0}
  , {tag: "Three", positive: Positive 3,value: perWeek 5000.0}
  , {tag: "Four", positive: Positive 4,value: biWeekly 5000.0}
  , {tag: "Five", positive: Positive 5,value: semiMonthly 5000.0}
  , {tag: "Six", positive: Positive 6,value: perHour {hoursPerWeek: 40.0, payPerHour: 17.0}}
  -- , {tag: "Seven", positive: unsafeCoerce 0,value: perHour {hoursPerWeek: 40.0, payPerHour: 17.0}} THIS FAILS

  ]

queryAllVariants :: PG.Connection -> Aff Unit
queryAllVariants conn = do
  results <- getState # runQuery conn {} 
  flip traverse_ results \r -> log $ spaces ["\nID:",show r.id,"\nTag:",show r.tag,"\nValue:", printIncomePerPeriod $ unwrap r.value,"\nPositive:",show r.positive,"\nCreated at:",formatDate $ unwrap r.created_at]

getState ::  Q _ (id :: Int, tag :: String, value :: JSONB IncomePerPeriod, positive :: PositiveInt, created_at :: TimestampTZ) _ _
getState = from variantsTable # select @"id, tag, value, positive, created_at"
