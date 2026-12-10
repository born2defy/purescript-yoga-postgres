module Yoga.TableConstraint where

import Prelude

import Data.Array (intercalate, null)
import Data.DateTime (DateTime)
import Data.String.CodeUnits as SCU
import Data.Symbol (class IsSymbol, reflectSymbol)
import JS.BigInt (BigInt)
import Prim.Row as Row
import TLDR.Combinators as C
import TLDR.Combinators.Class (class FailOnFail, class Parse)
import TLDR.List (Cons, Nil) as T
import TLDR.Matchers (type (&&&), type (|||), Match09)
import TLDR.Matchers as M
import TLDR.Result (Success)
import TLDR.Sugar (Bracket, L1, WSM, WS)
import Type.Function (type (#), type ($))
import Type.Proxy (Proxy(..))
import Yoga.Postgres.Schema (class CreateTableDDL, AutoIncrement, Jsonb, PrimaryKey, Table, createTableDDL)

class DropTableDDL :: Type -> Constraint
class DropTableDDL a where
  dropTableIfExistsDDL :: String

instance IsSymbol name => DropTableDDL (Table name cols) where
  dropTableIfExistsDDL = do
    let tableName = reflectSymbol (Proxy :: Proxy name)
    "DROP TABLE IF EXISTS " <> tableName <> " CASCADE"

class TableRows :: Type -> Row Type -> Constraint
class TableRows table rows | table -> rows
instance TableRows (Table name rows) rows

class IsTableDDL :: Type -> Row Type -> Constraint
class (TableRows table rows, DropTableDDL table, CreateTableDDL table) <= IsTableDDL table rows
instance (TableRows table rows, DropTableDDL table, CreateTableDDL table) => IsTableDDL table rows

type EventsTable = Table "events"
  ( id :: Int # PrimaryKey # AutoIncrement
  , title :: String
  , metadata :: Jsonb
  , tags :: Array String
  , created_at :: DateTime
  , view_count :: BigInt
  )

-- what we're making
createTableWithUniqueConstraint :: forall input @table result rows
   . Parse input ParseColumnNames Unit result Unit 
  => FailOnFail result
  => ValidateColumns result rows
  => EvalColumnNames result 
  => IsTableDDL table rows
  => String
  -> Proxy input 
  -> String
createTableWithUniqueConstraint constraintName _ = do
  let ddl = createTableDDL @table
      columnNames = evalColumnNames (Proxy @result)
      constraint = if null columnNames then "" else ", CONSTRAINT " <> constraintName <> " UNIQUE (" <> intercalate ", " columnNames <> "))"
  SCU.dropRight 1 ddl <> constraint

createTableWithUniqueConstraintIfNotExists :: forall input @table rows result 
   . Parse input ParseColumnNames Unit result Unit 
  => FailOnFail result
  => ValidateColumns result rows
  => EvalColumnNames result 
  => IsTableDDL table rows
  => String
  -> Proxy input 
  -> String
createTableWithUniqueConstraintIfNotExists constraintName _ = do
  let ddl = createTableDDL @table
      columnNames = evalColumnNames (Proxy @result)
      constraint = if null columnNames then "" else ", CONSTRAINT " <> constraintName <> " UNIQUE (" <> intercalate ", " columnNames <> "))"
      clippedDDL = SCU.dropRight 1 $ SCU.drop 12 ddl -- drop 12 from front to add IF NOT EXISTS command, drop 1 from end to add unique table constraint
  "CREATE TABLE IF NOT EXISTS" <> clippedDDL <> constraint

createTableDDLIfNotExists :: forall @a. CreateTableDDL a => String
createTableDDLIfNotExists = do
  let ddl = createTableDDL @a
  "CREATE TABLE IF NOT EXISTS" <> SCU.drop 12 ddl

testTable :: String
testTable = createTableWithUniqueConstraint @EventsTable "my constraint"  (Proxy @"(id, title, view_count)")

testTableIfNotExists :: String
testTableIfNotExists = createTableWithUniqueConstraintIfNotExists @EventsTable "my constraint"  (Proxy @"(id, title, view_count)")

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

-- | Parsing
parseText :: forall @parser @input result 
   . Parse input parser Unit result Unit 
  => FailOnFail result
  => EvalColumnNames result 
  => Array String
parseText = evalColumnNames (Proxy @result)

-- Parsing Table Constraint Columns
type ParseColumnNames = WS $ Bracket LParens ParseList RParens
type ParseList = WS $ C.SepBy ParseFieldName (WSM Comma)

type StartChar = M.Matchaz    ||| Underscore
type BodyChar  = M.MatchAlpha ||| Underscore
type MultiCharFieldName = StartChar &&& M.Some BodyChar &&& M.Many Match09
type ParseFieldName = WS $  (MultiCharFieldName |||M.Matchaz) 

type LParens    = L1 "("
type RParens    = L1 ")"
type Comma      = L1 ","
type Underscore = L1 "_"

testname :: Array String
testname = parseText @ParseFieldName @"_id"

--  tests
test1 :: Array String
test1 = parseText @ParseColumnNames @"(fkkkDDl, slsls )"

-- test2 :: Array String
-- test2 = parseText @ParseColumnNames @"[this,should,not,work]"

test3 :: Array String
test3 = parseText @ParseColumnNames @" (this,    should,   work )  "

test4 :: Array String
test4 = parseText @ParseColumnNames @"(this,    should,   workToo )"

-- test5 :: Array String
-- test5 = parseText @ParseColumnNames @" (this,   should, not , Work)"

test6 :: Array String
test6 = parseText @ParseColumnNames @" (this,   should, oWork)"

-- test7 :: Array String
-- test7 = parseText @ParseColumnNames @" (this,   should, not ,, oWork)" 

-- test8 :: Array String
-- test8 = parseText @ParseColumnNames @" (this,   should, not ,, oWork"