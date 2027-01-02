// How a size of the machine is said, which is measured in kilobytes: in whole gigabytes, since nobody decides by less of one.
const KB_OF_A_GB = 1024 * 1024;
export const inGigabytes = (kb: number): string => `${Math.round(kb / KB_OF_A_GB)} GB`;
