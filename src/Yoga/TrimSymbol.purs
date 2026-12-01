module Yoga.TrimSymbol where

import Prelude
import Data.Array (all, uncons)
import Data.Foldable (class Foldable, traverse_)
import Data.Maybe (Maybe(..))
import Data.Symbol (class IsSymbol, reflectSymbol)
import Effect (Effect)
import Effect.Console (logShow)
import Prim.Symbol as Symbol
import Type.Proxy (Proxy(..))

-- REPL sugar
pretty :: forall t a. Foldable t ⇒ Show a ⇒ t a → Effect Unit
pretty = traverse_ logShow

-- Skip leading spaces
class TrimStart :: Symbol -> Symbol -> Constraint
class TrimStart sym result | sym -> result

instance TrimStart "" ""
else instance
  ( Symbol.Cons head tail sym
  , TrimStartGo head tail result
  ) => TrimStart sym result

class TrimStartGo :: Symbol -> Symbol -> Symbol -> Constraint
class TrimStartGo head tail result | head tail -> result

instance TrimStart tail result => TrimStartGo " " tail result
else instance TrimStart tail result => TrimStartGo "," tail result
else instance Symbol.Cons head tail result => TrimStartGo head tail result

trimStart :: forall @string skipped
    . IsSymbol skipped
   => TrimStart string skipped
   => String
trimStart = reflectSymbol (Proxy @skipped)

try1 :: String
try1 = trimStart @"hell,oworld "

try2 :: String
try2 = trimStart @",hell oworld "

try3 :: String
try3 = trimStart @"  ,,  hell oworld "

allEqual :: forall a. Eq a => Array a -> Boolean
allEqual arr = case uncons arr of
  Nothing -> false 
  Just { head, tail } -> all (_ == head) tail

--| Trim Trailing Space
-- | Removes trailing spaces, tabs, and newlines from a Symbol
class TrimEnd (input :: Symbol) (output :: Symbol) | input -> output

instance trimEndEmpty :: TrimEnd "" ""
else instance trimEndStep ::
  ( Symbol.Cons head tail input
  , TrimEnd tail trimmedTail
  , HandleChar head trimmedTail output
  ) => TrimEnd input output

-- | Helper class to drop the character if the rest of the string became empty
class HandleChar (head :: Symbol) (tail :: Symbol) (output :: Symbol) | head tail -> output

instance      dropSpace   :: HandleChar " " "" ""
else instance dropTab     :: HandleChar "\t" "" ""
else instance dropNewline :: HandleChar "\n" "" ""
else instance dropCR      :: HandleChar "\r" "" ""
else instance dropComma   :: HandleChar "," "" ""
else instance dropPeriod  :: HandleChar "." "" ""
else instance keepChar    :: Symbol.Append head tail output => HandleChar head tail output

trimTrailingGarbage :: forall @string trimmed
   . IsSymbol string
  => IsSymbol trimmed   
  => TrimEnd string trimmed
  => String
trimTrailingGarbage = reflectSymbol (Proxy @trimmed)