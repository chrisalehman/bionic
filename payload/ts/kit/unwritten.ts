/** The body of an operation whose behaviour is not written yet. A call of one is a fault of the program. */
export function unwritten(operation: string): never {
  throw new Error(`the kit does not hold '${operation}' yet`);
}
