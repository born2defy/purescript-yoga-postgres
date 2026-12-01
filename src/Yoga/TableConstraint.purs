module Yoga.TableConstraint where

import Prelude

import Data.Array (intercalate, null)
import Data.DateTime (DateTime)
import Data.String.CodeUnits as SCU
import Data.Symbol (class IsSymbol, reflectSymbol)
import Data.Time (Millisecond)
import JS.BigInt (BigInt)
import Prim.Row as Row
import TLDR.Combinators (ParseAndThenIgnore)
import TLDR.Combinators as C
import TLDR.Combinators.Class (class FailOnFail, class Parse)
import TLDR.List (Cons, Nil) as T
import TLDR.Matchers (type (&&&), type (|||))
import TLDR.Matchers as M
import TLDR.Result (Success)
import TLDR.Sugar (Bracket, L1, WSM, WS)
import Type.Function (type (#), type ($))
import Type.Proxy (Proxy(..))
import Yoga.Postgres.Schema (class CreateTableDDL, AutoIncrement, Jsonb, PrimaryKey, Table, createTableDDL)

type EventsTable = Table "events"
  ( id :: Int # PrimaryKey # AutoIncrement
  , title :: String
  , metadata :: Jsonb
  , tags :: Array String
  , created_at :: DateTime
  , view_count :: BigInt
  )

-- what we're making
createTableWithUniqueConstraint :: forall input name rows result 
   . Parse input ParseColumnNames Unit result Unit 
  => FailOnFail result
  => ValidateColumns result rows
  => EvalColumnNames result 
  => CreateTableDDL (Table name rows)
  => String
  -> Proxy (Table name rows)
  -> Proxy input 
  -> String
createTableWithUniqueConstraint constraintName _ _ = do
  let ddl = createTableDDL @(Table name rows)
      columnNames = evalColumnNames (Proxy @result)
      constraint = if null columnNames then "" else ", CONSTRAINT " <> constraintName <> " UNIQUE (" <> intercalate ", " columnNames <> "))"
  SCU.dropRight 1 ddl <> constraint

test2 = createTableWithUniqueConstraint "my constraint" (Proxy @EventsTable) (Proxy @"(id, title, view_count)")

-- convert parsed type-level input to term-level array 
class EvalColumnNames :: Type -> Constraint
class EvalColumnNames result where
  evalColumnNames :: Proxy result -> Array String 

instance evalSuccess :: EvalColumnNames list => EvalColumnNames (Success list "")
  where evalColumnNames _ = evalColumnNames (Proxy @list)

instance evalListNil :: EvalColumnNames T.Nil
  where evalColumnNames _ = []

instance evalListCons :: 
  ( EvalColumnNames head
  , EvalColumnNames tail
  ) => EvalColumnNames (T.Cons head tail)
  where evalColumnNames _ = evalColumnNames (Proxy @head) <> evalColumnNames (Proxy @tail)

instance evalProxySymbol :: IsSymbol s => EvalColumnNames (Proxy s)
  where evalColumnNames _ = [reflectSymbol (Proxy @s)]

class ValidateColumns :: Type -> Row Type -> Constraint
class ValidateColumns list rows | list -> rows
instance validateColumnsSuccess :: ValidateColumns list rows => ValidateColumns (Success list "") rows
instance validateColumnsNil :: ValidateColumns T.Nil row 
instance 
  ( Row.Cons columnName anytype trash rows
  , UnProxy proxyColumnName columnName
  , ValidateColumns tail rows
  ) => ValidateColumns (T.Cons proxyColumnName tail) rows

class UnProxy :: Type -> Symbol -> Constraint
class UnProxy proxy_a a | proxy_a -> a
instance UnProxy (Proxy a) a

parseAndEval :: forall @input result
   . Parse input ParseColumnNames Unit result Unit 
  => FailOnFail result
  => EvalColumnNames result
  => Array String
parseAndEval = evalColumnNames (Proxy @result)

parseValidateEval :: forall @rows @input result
   . Parse input ParseColumnNames Unit result Unit 
  => FailOnFail result
  => ValidateColumns result rows
  => EvalColumnNames result
  => Array String
parseValidateEval = evalColumnNames (Proxy @result)

tryPVEValidRows = parseValidateEval @ValidRows
tryPVEInvalidRows = parseValidateEval @InvalidRows

-- | Parsing
parseText :: forall @parser @input result 
   . Parse input parser Unit result Unit 
  => FailOnFail result
  => Unit
  -> Proxy result
parseText _ = Proxy

-- Parsing Table Constraint Columns
type ParseColumnNames = WS 
  $ Bracket LParens ParseList RParens

type ParseList = WS 
  $ C.SepBy ParseFieldNameImp (WSM Comma)

type ParseFieldName = ParseAndThenIgnore ParseFieldNameImp M.EOF

type ParseFieldNameImp = WS 
    $ UnderscoreORaz
  &&& (M.Many UnderscoreORAZ) 
  &&& (M.Many M.Match09)

type UnderscoreORaz 
    = M.Matchaz 
  ||| Underscore

type UnderscoreORAZ 
    = M.MatchAlpha 
  ||| Underscore

type LParens = L1 "("
type RParens = L1 ")"
type Comma = L1 ","
type Underscore = L1 "_"

--testname = parseText @ParseFieldName @"_id" 

data Titty = Titty 

type ValidRows = 
  ( id :: Int
  , time :: Millisecond
  , mellons :: Array Titty
  )

type InvalidRows = 
  ( id2 :: Int
  , time :: Millisecond
  , mellons :: Array Titty
  )

--  tests
type P1 = " ( id, time, mellons)"
type P2 = " (     id, time, mellons)"
type P3 = " (   , , id,   time, mellons )  "
type P4 = " (   id, time, mellons.)"
type P5 = " (     , id, time, mellons,)"
type P6 = " (      id2, time, mellons)"
type P7 = " (      id2   )"
type P8 = " (     time, mellons]"
type P9 = " (     mellons)"

test1 = parseText @ParseColumnNames @"(fkkkDDl, slsls )" unit
--test2 = parseText @ParseColumnNames @"[this,should,not,work]" unit
test3 = parseText @ParseColumnNames @" (this,    should,   work )  " unit
test4 = parseText @ParseColumnNames @"(this,    should,   workToo )" unit
--test5 = parseText @ParseColumnNames @" (this,   should, not , Work)" unit
test6 = parseText @ParseColumnNames @" (this,   should, oWork)" unit
--test7 = parseText @ParseColumnNames @" (this,   should, not ,, oWork)" unit
--test8 = parseText @ParseColumnNames @" (this,   should, not ,, oWork" unit