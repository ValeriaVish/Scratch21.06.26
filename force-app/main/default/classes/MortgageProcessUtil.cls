public with sharing class MortgageProcessUtil {
    public static string getDateString(Date d) {
        string dtString = d == null
            ? null
            : String.join(
                  new List<String>{
                      String.valueOf(d.day()),
                      String.valueOf(d.month()),
                      String.valueOf(d.year())
                  },
                  '.'
              );
        return dtString;
    }
    public static string getDateString(Datetime dt) {
        return getDateString(dt.date());
    }
}