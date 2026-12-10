import { load, dump } from "js-yaml";

export const loadImpl = (left) => (right) => (str) => {
  try {
    const result = load(str);
    return right(result);
  } catch (e) {
    return left(e.message || String(e));
  }
};

export const dumpImpl = (foreignVal) => {
  return dump(foreignVal);
};

export const unsafeShowParseResult = (result) => {
    console.log(JSON.stringify(result, null, 2));
};