public with sharing class LoginHistoryService {
    public static List<LoginHistory> getLoginHistories(String timeFilter) {
        String query = 'SELECT Id, SourceIp, Application, LoginGeo.Latitude, LoginGeo.Longitude, ' +
                      'UserId, LoginGeo.City, LoginGeo.PostalCode, LoginGeo.Subdivision, LoginTime ' +
                      'FROM LoginHistory';
        
        List<String> whereClauses = new List<String>();
        whereClauses.add('LoginGeo.Latitude != null');
        whereClauses.add('LoginGeo.Longitude != null');
        
        if (!String.isEmpty(timeFilter) && timeFilter != 'All') {
            if (timeFilter == 'Today') {
                whereClauses.add('LoginTime = TODAY');
            } else if (timeFilter == 'ThisWeek') {
                whereClauses.add('LoginTime = THIS_WEEK');
            } else if (timeFilter == 'LastWeek') {
                whereClauses.add('LoginTime = LAST_WEEK');
            } else if (timeFilter == 'ThisMonth') {
                whereClauses.add('LoginTime = THIS_MONTH');
            }
        }
        
        if (!whereClauses.isEmpty()) {
            query += ' WHERE ' + String.join(whereClauses, ' AND ');
        }
        query += ' ORDER BY LoginTime DESC';
        
        return Database.query(query);
    }
}