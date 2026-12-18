module Yoga.LogForeignObject (logForeignObject) where

import Prelude
import Effect (Effect)
import Effect.Uncurried (EffectFn1, runEffectFn1)
import Foreign (Foreign)

foreign import logDeeplyNestedObject :: EffectFn1 Foreign Unit

logForeignObject :: Foreign -> Effect Unit
logForeignObject = runEffectFn1 logDeeplyNestedObject