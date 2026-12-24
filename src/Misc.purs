module Misc where

import Prelude

import Data.Array (intercalate, (:))
import Data.Array as Array
import Data.Array.NonEmpty (NonEmptyArray, fromArray)
import Data.Date (Date, canonicalDate)
import Data.Enum (toEnum)
import Data.Int as Int
import Data.Maybe (Maybe(..), fromJust, fromMaybe)
import Data.Monoid (guard)
import Data.Newtype (class Newtype, un)
import Data.String (Pattern(..), Replacement(..), split)
import Data.String as String
import Partial.Unsafe (unsafePartial)

-- | Number newtypes
class IsNumber a where
  toNumber :: a -> Number 

instance IsNumber Number where
  toNumber = identity

instance IsNumber Int where
  toNumber = Int.toNumber

-- | Safely divide by zero
infixl 7 safediv as ./.

words :: String -> Array String 
words = split (Pattern " ")

parens :: String -> String 
parens x = "(" <> x <> ")"

guardAla ::  ∀ a b
  .  Newtype b a 
  => Monoid b 
  => (a -> b)
  -> Boolean 
  -> a 
  -> a
guardAla nt isTrue x = un nt $ guard isTrue (nt x)

guardMaybe :: ∀ a b. Monoid b => Maybe a -> (a -> b) -> b
guardMaybe = case _ of 
  Just x -> \f -> f x 
  Nothing -> const mempty

infixr 6 concatMaybes as :.

concatMaybes :: ∀ a.  Maybe a -> Maybe (Array a) -> Maybe (Array a)
concatMaybes mx mxs | Just x <- mx = (x : _) <$> mxs
  | otherwise = mxs 

-- | Safely divide by zero
safediv ∷ Number -> Number -> Number
safediv _ y | y <= 0.0 = 0.0
safediv x y = x / y

safeDeleteAt :: ∀ a. Int -> Array a -> Array a
safeDeleteAt ix xs = fromMaybe xs $ Array.deleteAt ix xs

safeModifyAt :: ∀ a. Int -> (a -> a) -> Array a -> Array a
safeModifyAt ix f xs = fromMaybe xs $ Array.modifyAt ix f xs

safeIndex :: ∀ a. a -> Int -> Array a -> a
safeIndex x ix xs = fromMaybe x $ Array.index xs ix

safeElemIndex :: ∀ a. Eq a => Int -> a -> Array a -> Int
safeElemIndex ix x xs = fromMaybe ix $ Array.elemIndex x xs

-- | Unsafely convert known arrays into NonEmptyArray
unsafeFromArray :: ∀ a. Array a -> NonEmptyArray a
unsafeFromArray xs = unsafePartial $ fromJust $ fromArray xs

removeAllSpaces :: String -> String 
removeAllSpaces = String.replaceAll (Pattern " ") (Replacement mempty)

space :: String -> String -> String
space x y = x <> " " <> y 

infixr 5 space as <=>

spaces :: Array String -> String 
spaces = intercalate " "

-- | I know, don't ask
roughDate :: Int -> Int -> Int -> Date 
roughDate m d y =  unsafePartial fromJust $ canonicalDate <$> toEnum y <*> toEnum m <*> toEnum d
