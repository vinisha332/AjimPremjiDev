@RestResource(urlMapping='/visitorip/*')
global with sharing class VisitorIpService {
   @HttpGet
   global static String getIp() {
       String ip = 'Unknown';
       try {
           if (RestContext.request != null) {
               ip = RestContext.request.remoteAddress;
           }
       } catch (Exception e) {
           ip = 'Error: ' + e.getMessage();
       }
       return ip;
   }
}