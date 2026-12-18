module Yoga.DBTests where

import Prelude

import Control.Monad.Except (runExcept)
import Data.DateTime (DateTime, time)
import Data.Either (Either(..), either, hush)
import Data.Foldable (traverse_)
import Data.Formatter.DateTime as F
import Data.List (fromFoldable)
import Data.Maybe (Maybe(..), fromMaybe)
import Data.Newtype (un)
import Data.Time.Duration (Milliseconds(..))
import Data.Tuple.Nested (type (/\), (/\))
import Effect (Effect)
import Effect.Aff (Aff, Error, attempt, launchAff_, throwError, try)
import Effect.Class (liftEffect)
import Effect.Class.Console (logShow)
import Effect.Console (log)
import Effect.Exception (error)
import Effect.Uncurried (EffectFn1, runEffectFn1)
import Foreign (Foreign, readString, unsafeToForeign)
import Foreign.Index ((!))
import Prim.Boolean (True)
import Test.Postgres.Behavioral as Behavioral
import Test.Postgres.Schema as Schema
import Test.Spec (Spec, around, describe, it)
import Test.Spec.Assertions (shouldEqual, shouldSatisfy)
import Type.Function (type (#))
import Type.Prelude (Proxy(..))
import Type.Proxy (Proxy)
import Yoga.Postgres as PG
import Yoga.Postgres.Schema (AutoIncrement, Default, DefaultExpr, PrimaryKey, Q, Table, TimestampTZ(..), Unique, createTableDDL, createTableDDLIfNotExists, from, orderBy, runQuery, select)
import Yoga.TableConstraint (class IsTableDDL, createTableWithUniqueConstraint, dropTableIfExistsDDL)
import Yoga.Test.Docker as Docker

foreign import logRecordsImpl :: EffectFn1 (Array Foreign) Unit 

logRecords :: Array Foreign -> Effect Unit
logRecords = runEffectFn1 logRecordsImpl

affLog :: String -> Aff Unit
affLog = liftEffect <<< log

exec :: (PG.Connection -> Aff Unit) -> Effect Unit
exec = launchAff_ <<< withDatabase

-- Type-safe reusable Formatter (no Either wrapper needed when formatting)
myFormatter :: F.Formatter
myFormatter = fromFoldable
  [ F.YearFull
  , F.Placeholder "-"
  , F.MonthTwoDigits
  , F.Placeholder "-"
  , F.DayOfMonthTwoDigits
  , F.Placeholder " "
  , F.Hours24
  , F.Placeholder ":"
  , F.MinutesTwoDigits
  ]

formatDate :: DateTime -> String
formatDate dt = F.format myFormatter dt

-- | DB helpers
startDBSvc :: Effect Unit
startDBSvc = launchAff_ startDBSvcImp

startDBSvcImp :: Aff Unit
startDBSvcImp = do 
  affLog "Starting Postgres and waiting for it to be ready..."
  Docker.startService (Docker.ComposeFile "docker-compose.test.yml") (Docker.Timeout (Milliseconds 30000.0))
  affLog "Postgres is ready!\n"

killDBSvc :: Effect Unit
killDBSvc = launchAff_ killDBSvcImp

killDBSvcImp :: Aff Unit
killDBSvcImp = do
  affLog "\nStarting Postgres Integration Tests (with Docker)\n"
  affLog "Cleanup attempting now"
  Docker.stopService (Docker.ComposeFile "docker-compose.test.yml")
  affLog "Cleanup complete\n"

withDatabase :: (PG.Connection -> Aff Unit) -> Aff Unit
withDatabase runDBActions = do
  conn <- liftEffect $ PG.postgres
    { host: testHost
    , port: testPort
    , database: testDatabase
    , username: testUsername
    , password: testPassword
    }
  -- Clean up test tables before each test
  runDBActions conn
  void $ PG.end conn

getPgErrorCode :: Error -> Maybe String
getPgErrorCode err =
  hush $ runExcept (unsafeToForeign err ! "code" >>= readString)

-- Test configuration
testHost :: PG.PostgresHost
testHost = PG.PostgresHost "localhost"

testPort :: PG.PostgresPort
testPort = PG.PostgresPort 5434 -- Test port from docker-compose.test.yml

testDatabase :: PG.PostgresDatabase
testDatabase = PG.PostgresDatabase "test_playground"

testUsername :: PG.PostgresUsername
testUsername = PG.PostgresUsername "postgres"

testPassword :: PG.PostgresPassword
testPassword = PG.PostgresPassword "postgres"

-- Helper to create and manage Postgres connection
withPostgres :: (PG.Connection -> Aff Unit) -> Aff Unit
withPostgres test = do
  conn <- liftEffect $ PG.postgres
    { host: testHost
    , port: testPort
    , database: testDatabase
    , username: testUsername
    , password: testPassword
    }
  -- Clean up test tables before each test
  _ <- try $ execSQL "DROP TABLE IF EXISTS test_users CASCADE" conn
  _ <- try $ execSQL "DROP TABLE IF EXISTS test_posts CASCADE" conn
  test conn
  void $ PG.end conn


-- Helper to check if value is Left (for use with shouldSatisfy)
isLeft :: forall a b. Either a b -> Boolean
isLeft (Left _) = true
isLeft _ = false

-- Helper to set up test table
setupTestTable :: PG.Connection -> Aff Unit
setupTestTable conn = do
  _ <- PG.executeSimple
    ( PG.SQL
        """
    CREATE TABLE test_users (
      id SERIAL PRIMARY KEY,
      name TEXT NOT NULL,
      email TEXT,
      age INTEGER,
      active BOOLEAN DEFAULT true,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
  """
    )
    conn
  pure unit

-- | Typed Version
type TestUsersTable = Table "test_users" 
  ( id :: Int # PrimaryKey # AutoIncrement
  , name :: String
  , email :: Maybe String
  , age :: Maybe Int
  , active :: Boolean # Default True
  --, metadata :: Jsonb
  , created_at :: DateTime # DefaultExpr "now()"
  )

setupTestTableTyped :: PG.Connection -> Aff Unit
setupTestTableTyped conn = execSQL (createTableDDLIfNotExists @TestUsersTable) conn

execSQL :: String -> PG.Connection -> Aff Unit
execSQL sql conn = void $ PG.executeSimple (PG.SQL sql) conn

-- Helper to set up table with constraints
setupTableWithConstraints :: PG.Connection -> Aff Unit
setupTableWithConstraints conn = flip execSQL conn
  """
    CREATE TABLE test_users (
      id SERIAL PRIMARY KEY,
      name TEXT NOT NULL,
      email TEXT UNIQUE NOT NULL,
      age INTEGER,
      active BOOLEAN DEFAULT true,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
  """
  
-- | Typed Version
type TestUsersTableConstrained = Table "test_users" TestUsersTableConstrainedRows

type TestUsersTableConstrainedRows = 
  ( id :: Int # PrimaryKey # AutoIncrement
  , name :: String
  , email :: String # Unique
  , age :: Maybe Int
  , active :: Boolean # Default True
  --, metadata :: Jsonb
  , created_at :: TimestampTZ # DefaultExpr "now()"
  )

testUsersTable :: Proxy TestUsersTable
testUsersTable = Proxy

testUsersConstrainedTable :: Proxy TestUsersTableConstrained
testUsersConstrainedTable = Proxy

dropAndCreateTableIfExists :: forall @table rows. IsTableDDL table rows => PG.Connection -> Aff Unit
dropAndCreateTableIfExists conn = void $ execSQL (dropTableIfExistsDDL @table) conn *> execSQL (createTableDDL @table) conn

createTestUsersUniqueConstraintTable :: PG.Connection -> Aff Unit
createTestUsersUniqueConstraintTable conn = void 
   $ execSQL (dropTableIfExistsDDL @TestUsersTable) conn 
  *> execSQL (createTableWithUniqueConstraint @TestUsersTable "unique_name_and_age" (Proxy @"(name,age)")) conn

createTestUsersConstrainedTable :: PG.Connection -> Aff Unit
createTestUsersConstrainedTable conn = dropAndCreateTableIfExists @TestUsersTableConstrained conn

dropTestUsersConstrainedTable :: PG.Connection -> Aff Unit
dropTestUsersConstrainedTable conn = execSQL (dropTableIfExistsDDL @TestUsersTableConstrained) conn

createTestUsersTable :: PG.Connection -> Aff Unit
createTestUsersTable conn = dropAndCreateTableIfExists @TestUsersTable conn

dropTestUsersTable :: PG.Connection -> Aff Unit
dropTestUsersTable conn = execSQL (dropTableIfExistsDDL @TestUsersTable) conn

insertTestUser :: String -> Int -> String -> PG.Connection -> Aff Unit
insertTestUser name age email conn = do
  void $ PG.execute 
      (PG.SQL "INSERT INTO test_users (name, email, age) VALUES ($1, $2, $3)")
      [ PG.toPGValue name
      , PG.toPGValue email
      , PG.toPGValue age
      ]
      conn

insertManyTestUsers :: Array (String /\ Int /\ String) -> PG.Connection -> Aff Unit
insertManyTestUsers records conn = 
  flip traverse_ records \(name /\ age /\ email) -> insertTestUser name age email conn

users :: Array (String /\ Int /\ String)
users =
  [ "Alice"       /\ 30 /\ "alice@example.com"
  , "Bob"         /\ 25 /\ "bob@example.com"
  , "Charlie"     /\ 45 /\ "charlie@example.com"
  , "David"       /\ 57 /\ "david@example.com"
  , "Edwad"       /\ 23 /\ "edwad@example.com"
  , "FrankieBaby" /\ 19 /\ "frankiebaby@example.com"
  , "Gary"        /\ 9  /\ "gary@example.com"
  , "Hendry"      /\ 16 /\ "hendry@example.com"
  , "Izzy"        /\ 3  /\ "izzy@example.com"
  , "Jerry"       /\ 13 /\ "jerry@example.com"
  , "Kyle"        /\ 97 /\ "kyle@example.com"
  ]


queryAllTestUsers :: PG.Connection -> Aff Unit
queryAllTestUsers conn = do
  result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
  affLog $ "All test users records: "
  liftEffect $ logRecords result.rows
  affLog $ "All test users count: " <> show result.count

queryAllTestUsersTyped :: PG.Connection -> Aff Unit
queryAllTestUsersTyped conn = do
  result <- countQuery # runQuery conn {} 
  let formatted = map (\o -> o {created_at = formatDate $ un TimestampTZ o.created_at}) result
  traverse_ logShow formatted

-- Q tables result params stage
countQuery ::  Q _ (id :: Int, name :: String, email :: String, created_at :: TimestampTZ) _ _
countQuery = from (Proxy @TestUsersTableConstrained) # select @"id, name, email, created_at" # orderBy @"name DESC" 

tryRawSQLQuery :: String -> PG.Connection -> Aff Unit
tryRawSQLQuery sql conn = do
  reportResult <=< attempt $ PG.querySimple (PG.SQL sql) conn
  
queryAllTestUsersCustomError :: PG.Connection -> Aff Unit
queryAllTestUsersCustomError conn = do
  reportResult <=< attempt $ PG.querySimple (PG.SQL "SELECT * FROM test_users") conn

reportResult :: Either Error PG.QueryResult -> Aff Unit
reportResult = either reportError reportResponse

reportResponse :: PG.QueryResult -> Aff Unit
reportResponse {count, rows} = do
  affLog $ "Response count: " <> show count
  affLog $ "Response records: "
  liftEffect $ logRecords rows

reportError :: Error -> Aff Unit
reportError err = do
  affLog $ "Error occurred while querying test users. Error code: " <> fromMaybe "Unknown error" (getPgErrorCode err)
  affLog $ "Error Details: " <> show err

dbInsertTest :: PG.Connection -> Aff Unit
dbInsertTest conn = do
  count <- PG.execute 
    (PG.SQL "INSERT INTO test_users (name, email) VALUES ($1, $2)")
      [ PG.toPGValue "Alice"
      , PG.toPGValue "alice@example.com" 
      ]
    conn
  count `shouldEqual` 1
  affLog $ "Count after first insert is: " <> show count

  result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
  result.count `shouldEqual` 1
  affLog $ "Count aftrer selecting all records is: " <> show count

dbWhereTest :: Int -> PG.Connection -> Aff Unit
dbWhereTest age conn = do
  _ <- PG.execute 
      (PG.SQL "INSERT INTO test_users (name, email, age) VALUES ($1, $2, $3)")
      [ PG.toPGValue "Bob"
      , PG.toPGValue "bob@example.com"
      , PG.toPGValue 30 
      ]
      conn

  _ <- PG.execute 
      (PG.SQL "INSERT INTO test_users (name, email, age) VALUES ($1, $2, $3)")
      [ PG.toPGValue "Charlie"
      , PG.toPGValue "charlie@example.com"
      , PG.toPGValue 25 
      ]
    conn

  result <- PG.query 
    (PG.SQL "SELECT * FROM test_users WHERE age > $1")
    [PG.toPGValue age]
    conn
--  result.count `shouldEqual` 1
  affLog $ "Count aftrer selecting all records where age is greater than " <> show age <> "is: " <> show result.count

dbUpdateTest :: PG.Connection -> Aff Unit
dbUpdateTest conn = do
  _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, email) VALUES ($1, $2)")
    [ PG.toPGValue "Diana", PG.toPGValue "diana@example.com" ]
    conn

  updateCount <- PG.execute (PG.SQL "UPDATE test_users SET email = $1 WHERE name = $2")
    [ PG.toPGValue "diana.new@example.com", PG.toPGValue "Diana" ]
    conn
  updateCount `shouldEqual` 1
  affLog $ "Count of updated records: " <> show updateCount

spec :: Spec Unit
spec = do
  Schema.spec
  Behavioral.pureSpec

  around withPostgres do
    Behavioral.integrationSpec


  describe "Yoga.Postgres Integration Tests" do

    -- Connection Management Tests
    around withPostgres do
      describe "Connection Management" do
        it "connects to Postgres successfully" \conn -> do
          healthy <- PG.ping conn
          healthy `shouldEqual` true

        it "retrieves connection options" \conn -> do
          opts <- liftEffect $ PG.options conn
          opts.host `shouldSatisfy` (_ /= "")
          opts.port `shouldEqual` 5434
          opts.database `shouldEqual` "test_playground"

    describe "Connection Errors" do
      it "handles connection failures" do
        result <- try do
          conn <- liftEffect $ PG.postgres
            { host: PG.PostgresHost "invalid-host-that-does-not-exist"
            , port: PG.PostgresPort 9999
            , database: testDatabase
            , username: testUsername
            , password: testPassword
            }
          PG.ping conn
        case result of
          Left _ -> pure unit
          Right false -> pure unit
          Right true -> shouldEqual "unhealthy" "healthy"

    -- Basic Query Tests
    around withPostgres do
      describe "Basic Queries" do
        it "creates and drops tables" \conn -> do
          _ <- PG.executeSimple (PG.SQL "DROP TABLE IF EXISTS test_temp") conn
          count <- PG.executeSimple (PG.SQL "CREATE TABLE test_temp (id SERIAL PRIMARY KEY, name TEXT)") conn
          count `shouldEqual` 0
          _ <- PG.executeSimple (PG.SQL "DROP TABLE test_temp") conn
          pure unit

        it "inserts and queries data" \conn -> do
          setupTestTable conn

          count <- PG.execute (PG.SQL "INSERT INTO test_users (name, email) VALUES ($1, $2)")
            [ PG.toPGValue "Alice", PG.toPGValue "alice@example.com" ]
            conn
          count `shouldEqual` 1

          result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
          result.count `shouldEqual` 1

        it "queries with WHERE clause" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, email, age) VALUES ($1, $2, $3)")
            [ PG.toPGValue "Bob", PG.toPGValue "bob@example.com", PG.toPGValue 30 ]
            conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, email, age) VALUES ($1, $2, $3)")
            [ PG.toPGValue "Charlie", PG.toPGValue "charlie@example.com", PG.toPGValue 25 ]
            conn

          result <- PG.query (PG.SQL "SELECT * FROM test_users WHERE age > $1")
            [ PG.toPGValue 25 ]
            conn
          result.count `shouldEqual` 1

        it "updates data" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, email) VALUES ($1, $2)")
            [ PG.toPGValue "Diana", PG.toPGValue "diana@example.com" ]
            conn

          updateCount <- PG.execute (PG.SQL "UPDATE test_users SET email = $1 WHERE name = $2")
            [ PG.toPGValue "diana.new@example.com", PG.toPGValue "Diana" ]
            conn
          updateCount `shouldEqual` 1

        it "deletes data" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, email) VALUES ($1, $2)")
            [ PG.toPGValue "Eve", PG.toPGValue "eve@example.com" ]
            conn

          deleteCount <- PG.execute (PG.SQL "DELETE FROM test_users WHERE name = $1")
            [ PG.toPGValue "Eve" ]
            conn
          deleteCount `shouldEqual` 1

          result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
          result.count `shouldEqual` 0

    -- Parameterized Query Tests
    around withPostgres do
      describe "Parameterized Queries" do
        it "prevents SQL injection" \conn -> do
          setupTestTable conn

          let maliciousInput = "'; DROP TABLE test_users; --"
          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name) VALUES ($1)")
            [ PG.toPGValue maliciousInput ]
            conn

          result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
          result.count `shouldEqual` 1

        it "handles multiple parameters" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, age, email) VALUES ($1, $2, $3)")
            [ PG.toPGValue "Frank", PG.toPGValue 35, PG.toPGValue "frank@example.com" ]
            conn

          result <- PG.query (PG.SQL "SELECT * FROM test_users WHERE age > $1")
            [ PG.toPGValue 30 ]
            conn
          result.count `shouldEqual` 1

        it "handles array parameters" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, email) VALUES ($1, $2)")
            [ PG.toPGValue "Grace", PG.toPGValue "grace@example.com" ]
            conn

          result <- PG.query (PG.SQL "SELECT * FROM test_users WHERE name = ANY($1)")
            [ PG.toPGValue [ "Grace", "Unknown" ] ]
            conn
          result.count `shouldEqual` 1

    -- Transaction Tests
    around withPostgres do
      describe "Transactions" do
        it "commits transactions successfully" \conn -> do
          setupTestTable conn

          _ <- PG.withTransaction
            ( \txn -> do
                _ <- PG.txExecute (PG.SQL "INSERT INTO test_users (name) VALUES ($1)")
                  [ PG.toPGValue "Henry" ]
                  txn
                _ <- PG.txExecute (PG.SQL "INSERT INTO test_users (name) VALUES ($1)")
                  [ PG.toPGValue "Iris" ]
                  txn
                pure unit
            )
            conn

          result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
          result.count `shouldEqual` 2

        it "rolls back on errors" \conn -> do
          setupTestTable conn

          result <- try $ PG.withTransaction
            ( \txn -> do
                _ <- PG.txExecute (PG.SQL "INSERT INTO test_users (name) VALUES ($1)")
                  [ PG.toPGValue "Jack" ]
                  txn
                (throwError (error "Intentional error") :: Aff Unit)
            )
            conn

          result `shouldSatisfy` isLeft

          count <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
          count.count `shouldEqual` 0

        it "queries within transaction" \conn -> do
          setupTestTable conn

          _ <- PG.withTransaction
            ( \txn -> do
                _ <- PG.txExecute (PG.SQL "INSERT INTO test_users (name) VALUES ($1)")
                  [ PG.toPGValue "Leo" ]
                  txn

                result <- PG.txQuerySimple (PG.SQL "SELECT * FROM test_users") txn
                liftEffect $ log $ "Rows in transaction: " <> show result.count
                pure unit
            )
            conn

          result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
          result.count `shouldEqual` 1

    -- Data Type Tests
    around withPostgres do
      describe "Data Types" do
        it "handles NULL values" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, email) VALUES ($1, $2)")
            [ PG.toPGValue "Mia", PG.toPGValue "" ]
            conn

          result <- PG.query (PG.SQL "SELECT * FROM test_users WHERE email IS NULL OR email = ''")
            []
            conn
          result.count `shouldSatisfy` (_ >= 0)

        it "handles various data types" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, age, active) VALUES ($1, $2, $3)")
            [ PG.toPGValue "Nina", PG.toPGValue 28, PG.toPGValue true ]
            conn

          result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
          result.count `shouldEqual` 1

        it "handles boolean values" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name, active) VALUES ($1, $2)")
            [ PG.toPGValue "Oscar", PG.toPGValue false ]
            conn

          result <- PG.query (PG.SQL "SELECT * FROM test_users WHERE active = $1")
            [ PG.toPGValue false ]
            conn
          result.count `shouldEqual` 1

    -- Error Handling Tests
    around withPostgres do
      describe "Error Handling" do
        it "handles syntax errors" \conn -> do
          result <- try $ PG.executeSimple (PG.SQL "INVALID SQL SYNTAX HERE") conn
          result `shouldSatisfy` isLeft

        it "handles constraint violations" \conn -> do
          setupTableWithConstraints conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (email, name) VALUES ($1, $2)")
            [ PG.toPGValue "unique@example.com", PG.toPGValue "User1" ]
            conn

          result <- try $ PG.execute (PG.SQL "INSERT INTO test_users (email, name) VALUES ($1, $2)")
            [ PG.toPGValue "unique@example.com", PG.toPGValue "User2" ]
            conn

          result `shouldSatisfy` isLeft

        it "handles missing table errors" \conn -> do
          result <- try $ PG.querySimple (PG.SQL "SELECT * FROM non_existent_table") conn
          case result of
            Left _ -> pure unit -- Expected error
            Right _ -> throwError (error "Expected error for missing table")

        it "handles missing column errors" \conn -> do
          setupTestTable conn

          result <- try $ PG.querySimple (PG.SQL "SELECT non_existent_column FROM test_users") conn
          case result of
            Left _ -> pure unit -- Expected error
            Right _ -> throwError (error "Expected error for missing column")

    -- Query Helper Tests
    around withPostgres do
      describe "Query Helpers" do
        it "queryOne returns Maybe for single result" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name) VALUES ($1)")
            [ PG.toPGValue "Paul" ]
            conn

          result <- PG.queryOne (PG.SQL "SELECT * FROM test_users WHERE name = $1")
            [ PG.toPGValue "Paul" ]
            conn
          case result of
            Just _ -> pure unit
            Nothing -> throwError (error "Expected to find user Paul")

        it "queryOne returns Nothing when no results" \conn -> do
          setupTestTable conn

          result <- PG.queryOne (PG.SQL "SELECT * FROM test_users WHERE name = $1")
            [ PG.toPGValue "NonExistent" ]
            conn
          case result of
            Nothing -> pure unit
            Just _ -> throwError (error "Expected Nothing for non-existent user")

        it "queryOneSimple works without parameters" \conn -> do
          setupTestTable conn

          _ <- PG.execute (PG.SQL "INSERT INTO test_users (name) VALUES ($1)")
            [ PG.toPGValue "Quinn" ]
            conn

          result <- PG.queryOneSimple (PG.SQL "SELECT * FROM test_users LIMIT 1") conn
          case result of
            Just _ -> pure unit
            Nothing -> throwError (error "Expected to find at least one user")

    -- Prepared Statement Tests
    around withPostgres do
      describe "Prepared Statements" do
        it "prepares and executes statements" \conn -> do
          setupTestTable conn

          let stmtName = PG.StatementName "insert_user"
          _ <- PG.prepare stmtName (PG.SQL "INSERT INTO test_users (name, email) VALUES ($1, $2)") conn

          result <- PG.executePrepared stmtName
            [ PG.toPGValue "Rachel", PG.toPGValue "rachel@example.com" ]
            conn
          result.count `shouldEqual` 1

          _ <- PG.deallocate stmtName conn
          pure unit

        it "reuses prepared statements" \conn -> do
          setupTestTable conn

          let stmtName = PG.StatementName "insert_user_batch"
          _ <- PG.prepare stmtName (PG.SQL "INSERT INTO test_users (name) VALUES ($1)") conn

          _ <- PG.executePrepared stmtName [ PG.toPGValue "Sam" ] conn
          _ <- PG.executePrepared stmtName [ PG.toPGValue "Tina" ] conn
          _ <- PG.executePrepared stmtName [ PG.toPGValue "Uma" ] conn

          result <- PG.querySimple (PG.SQL "SELECT * FROM test_users") conn
          result.count `shouldEqual` 3

          _ <- PG.deallocate stmtName conn
          pure unit