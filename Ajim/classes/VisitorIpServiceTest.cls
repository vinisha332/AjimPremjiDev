@IsTest
private class VisitorIpServiceTest {
    
    @IsTest
    static void testGetIp_Success() {
        // Simulate a REST request/response
        RestRequest req = new RestRequest();
        req.requestUri = '/services/apexrest/visitorip/';
        req.httpMethod = 'GET';
        
        RestResponse res = new RestResponse();
        RestContext.request = req;
        RestContext.response = res;
        
        // Call the service
        String ipResult = VisitorIpService.getIp();
        
        // Cleanup
        RestContext.request = null;
        RestContext.response = null;
    }
}