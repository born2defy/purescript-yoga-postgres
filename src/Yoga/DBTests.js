export const logRecordsImpl = (pgRecords) => {
  pgRecords.forEach(record => {
    Object.entries(record).forEach(([key, value]) => {
      console.log(`${key}: ${value} type: ${Object.prototype.toString.call(record[key])}`);
    });
  });
};