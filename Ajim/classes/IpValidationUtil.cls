public class IpValidationUtil {
    public static Boolean isValidIpAddress(String ipAddress) {
        if (String.isBlank(ipAddress)) {
            System.debug('Invalid IP address: null or empty');
            return false;
        }

        // IPv4 validation
        String ipv4Pattern = '^(?:(?:25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\\.){3}(?:25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$';
        Pattern ipv4Regex = Pattern.compile(ipv4Pattern);
        Matcher ipv4Matcher = ipv4Regex.matcher(ipAddress);
        if (ipv4Matcher.matches()) {
            // Check for private IPv4 ranges
            if (ipAddress.startsWith('10.') ||
                ipAddress.startsWith('192.168.') ||
                (ipAddress.startsWith('172.') && 
                 Integer.valueOf(ipAddress.split('\\.')[1]) >= 16 && 
                 Integer.valueOf(ipAddress.split('\\.')[1]) <= 31)) {
                System.debug('Private IPv4 address detected: ' + ipAddress);
                return false;
            }
            System.debug('Valid IPv4 address: ' + ipAddress);
            return true;
        }

        // IPv6 validation (simplified)
        String ipv6Pattern = '^([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}$|^([0-9a-fA-F]{1,4}:){1,7}:$|^([0-9a-fA-F]{1,4}:){1,6}:[0-9a-fA-F]{1,4}$';
        Pattern ipv6Regex = Pattern.compile(ipv6Pattern);
        Matcher ipv6Matcher = ipv6Regex.matcher(ipAddress);
        if (ipv6Matcher.matches()) {
            System.debug('Valid IPv6 address: ' + ipAddress);
            return true;
        }

        System.debug('Invalid IP address format: ' + ipAddress);
        return false;
    }
}