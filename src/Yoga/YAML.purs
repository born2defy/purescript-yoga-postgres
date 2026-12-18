module Yoga.YAML where

import Prelude
import Data.Either (Either(..), hush)
import Data.List.NonEmpty (singleton)
import Data.Maybe (Maybe(..), maybe)
import Effect (Effect)
import Effect.Class.Console (log, logShow)
import Effect.Exception (try)
import Foreign (Foreign, ForeignError(..))
import Node.Encoding (Encoding(UTF8))
import Node.FS.Sync (readTextFile, writeTextFile)
import Node.Path (FilePath)
import Node.Path as Path
import Yoga.JSON (class ReadForeign, class WriteForeign, E, read, write)
import Yoga.LogForeignObject (logForeignObject)

foreign import loadImpl
  :: forall r
   . (String -> r)
  -> (Foreign -> r)
  -> String
  -> r

foreign import dumpImpl :: Foreign -> String

unsafeShowParseResult :: Foreign -> Effect Unit
unsafeShowParseResult = logForeignObject

dockerComposeRelativeFilePath :: Effect FilePath
dockerComposeRelativeFilePath = concatAbsolutePath [".","docker-compose.test.yml"]

concatAbsolutePath :: Array FilePath -> Effect FilePath
concatAbsolutePath = Path.resolve [] <<< Path.concat

type DockerCompose = 
  { services :: 
      { postgres :: 
          { image :: String
          , environment :: 
              { "POSTGRES_USER" :: String 
              , "POSTGRES_PASSWORD" :: String 
              , "POSTGRES_DB" :: String 
              } 
          , ports :: Array String
          , healthcheck :: 
              { test :: Array String
              , interval :: String
              , timeout :: String
              , retries :: Int
              }
           } 
      }   
  }
   
readFileAsYAML :: forall @a. ReadForeign a => FilePath -> Effect (E a)
readFileAsYAML =  pure <<< readYAML <=< readTextFile UTF8

-- | Parse a raw YAML string into a Foreign value, catching js-yaml syntax errors.
parseYAML :: String -> E Foreign
parseYAML = loadImpl (Left <<< singleton <<< ForeignError) Right

-- | Deserialize a YAML string into a PureScript type `a`.
readYAML :: forall @a. ReadForeign a => String -> E a
readYAML = read @a <=< parseYAML

-- | Deserialize a YAML string into `Maybe a`, discarding error details.
readYAML_ :: forall @a. ReadForeign a => String -> Maybe a
readYAML_ = hush <<< readYAML

-- | Serialize a PureScript value `a` into a YAML string.
writeYAML :: forall a. WriteForeign a => a -> String
writeYAML = dumpImpl <<< write

-- | Parse YAML files with error logging
parseYAMLFile :: forall @result
   . ReadForeign result
  => Show result
  => FilePath 
  -> Effect (Maybe result)
parseYAMLFile path = do
  fileContents <- try $ readTextFile UTF8 path
  case fileContents of
    Left err -> do 
      log $ "Error reading file: " <> show err
      pure Nothing
    Right contents -> do
      let parseResult = readYAML @result contents
      case parseResult of
        Left err -> do 
          log $ "Error parsing YAML: " <> show err
          pure Nothing
        Right parsed -> do
          log "Parsed YAML successfully:"
          logShow parsed
          pure $ hush parseResult

-- | testing
testDockerYAML :: Effect Unit
testDockerYAML = do
  readpath  <- dockerComposeRelativeFilePath
  writePath <- dockerComposeRelativeWritePath

  writeTextFile UTF8 writePath $ writeYAML dockerfile
  mReadResult  <- parseYAMLFile @DockerCompose readpath
  mWriteResult  <- parseYAMLFile @DockerCompose writePath
  
  log "Testing equality of YAML files"
  let result = test <$> mReadResult <*> mWriteResult
  maybe (pure unit) log result

  where 
  test y1 y2  
      = testWithMsg "Ports:"            _.services.postgres.ports                           y1 y2
    <> testWithMsg  "Image:"            _.services.postgres.image                           y1 y2
    <> testWithMsg "POSTGRES_USER:"     _.services.postgres.environment."POSTGRES_USER"     y1 y2
    <> testWithMsg "POSTGRES_PASSWORD:" _.services.postgres.environment."POSTGRES_PASSWORD" y1 y2
    <> testWithMsg "POSTGRES_DB:"       _.services.postgres.environment."POSTGRES_DB"       y1 y2
    <> testWithMsg "Test:"              _.services.postgres.healthcheck.test                y1 y2
    <> testWithMsg "Test:"              _.services.postgres.healthcheck.test                y1 y2
    <> testWithMsg "Interval:"          _.services.postgres.healthcheck.interval            y1 y2
    <> testWithMsg "Timeout:"           _.services.postgres.healthcheck.timeout             y1 y2
    <> testWithMsg "Retries:"           _.services.postgres.healthcheck.retries             y1 y2

  testWithMsg :: forall a. Show a => Eq a => String -> (DockerCompose -> a) -> DockerCompose -> DockerCompose -> String
  testWithMsg msg f readY writeY = 
    let readYVal  = f readY
        writeYVal = f writeY
    in  msg <> " readY = " <> show readYVal <>  " and writeY = " <> show writeYVal <> " . Their equality is: " <> show (readYVal == writeYVal) <> "\n"

dockerComposeRelativeWritePath :: Effect FilePath
dockerComposeRelativeWritePath = concatAbsolutePath [".","docker-compose.test2.yml"]

dockerfile :: DockerCompose
dockerfile = 
  { services: 
      { postgres:
          { image: "postgres:17"
          , environment:
              { "POSTGRES_USER": "postgres" 
              , "POSTGRES_PASSWORD": "postgres" 
              , "POSTGRES_DB": "test_playground" 
              } 
          , ports: ["5434:5432"]
          , healthcheck:
              { test: ["CMD-SHELL", "pg_isready -U postgres"]
              , interval: "2s"
              , timeout: "5s"
              , retries: 10
              }
          }
      }
  }