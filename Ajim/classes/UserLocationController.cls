public with sharing class UserLocationController {
   public class Address {
       public String city;
       public String state;
       public String country;
       public String postcode;
   }
   public class GeoResponse {
       public String display_name;
       public Address address;
   }
   @AuraEnabled
   public static void saveLocation(Double lat, Double lon) {
       // Call OpenStreetMap Nominatim API
       String url = 'https://nominatim.openstreetmap.org/reverse?format=json&lat='
                  + lat + '&lon=' + lon;
       Http http = new Http();
       HttpRequest req = new HttpRequest();
       req.setEndpoint(url);
       req.setMethod('GET');
       req.setHeader('User-Agent', 'SalesforceApp/1.0');
       HttpResponse res = http.send(req);
       if (res.getStatusCode() == 200) {
           GeoResponse geo = (GeoResponse) JSON.deserialize(res.getBody(), GeoResponse.class);
           // Example: Save to User record (or custom object)
           User u = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
           u.City = geo.address.city;
           u.Country = geo.address.country;
           update u;
       } else {
           throw new AuraHandledException('Reverse geocode failed: ' + res.getStatus());
       }
   }
}