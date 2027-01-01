// What a function that can fail returns. "No", "nothing" and "could not be read" are three answers: the first two are
// values, and only the third is an error, so no caller can take a failure for an empty answer.

export type Result<T, E> =
  | { readonly ok: true; readonly value: T }
  | { readonly ok: false; readonly error: E };

export const succeeded = <T>(value: T): Result<T, never> => ({ ok: true, value });
export const failed = <E>(error: E): Result<never, E> => ({ ok: false, error });
