module Yoga.YAML where

import Prelude

import Data.Array (concat, intercalate)
import Data.Either (Either(..), hush)
import Data.Foldable (traverse_)
import Data.List.NonEmpty (singleton)
import Data.Maybe (Maybe(..))
import Effect (Effect)
import Effect.Class.Console (log, logShow)
import Effect.Exception (try)
import Effect.Uncurried (EffectFn1, runEffectFn1)
import Foreign (Foreign, ForeignError(..))
import Node.Encoding (Encoding(UTF8))
import Node.FS.Sync (readTextFile)
import Node.Path (FilePath)
import Node.Path as Path
import Yoga.JSON (class ReadForeign, class WriteForeign, E, read, write)

foreign import loadImpl
  :: forall r
   . (String -> r)
  -> (Foreign -> r)
  -> String
  -> r

foreign import dumpImpl :: Foreign -> String

foreign import unsafeShowParseResult :: forall r. EffectFn1 r Unit

dockerComposeFile :: FilePath
dockerComposeFile = "docker-compose.test.yml"

makeRelativeToCWD :: FilePath -> FilePath
makeRelativeToCWD = Path.concat <<< append ["."] <<< pure 

makeAbsolute :: FilePath -> Effect FilePath
makeAbsolute = Path.resolve [] 

dockerComposeFilePath :: Effect FilePath
dockerComposeFilePath = makeAbsolute $ makeRelativeToCWD dockerComposeFile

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

readDockerYAMLRaw :: Effect Unit
readDockerYAMLRaw = do
  path <- dockerComposeFilePath
  showYAMLFileRaw path

readDockerYAML :: Effect Unit
readDockerYAML = do
  path <- dockerComposeFilePath
  mresult <- showYAMLFile @DockerCompose path
  flip traverse_ mresult \result -> do
    log $ append "Docker ports: " $ intercalate ", " result.services.postgres.ports
    log $ append "Docker User_Name: " result.services.postgres.environment."POSTGRES_USER"
    log $ append "Docker Password: " result.services.postgres.environment."POSTGRES_PASSWORD"
    log $ append "Docker DB: " result.services.postgres.environment."POSTGRES_DB"
   
readFileAsYAML :: forall @a. ReadForeign a => FilePath -> Effect (E a)
readFileAsYAML =  pure <<< readYAML <=< readTextFile UTF8

showYAMLFileRaw :: FilePath -> Effect Unit
showYAMLFileRaw path = do
  fileContents <- try $ readTextFile UTF8 path
  case fileContents of
    Left err -> log $ "Error reading file: " <> show err
    Right contents -> do
      let parseResult = parseYAML contents
      case parseResult of
        Left err -> log $ "Error parsing YAML: " <> show err
        Right parsed -> do
          log "Parsed YAML successfully:"
          runEffectFn1 unsafeShowParseResult parsed

showYAMLFile :: forall @result
   . ReadForeign result
  => Show result
  => FilePath 
  -> Effect (Maybe result)
showYAMLFile path = do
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