@IsTest
public class IpValidationUtilTest {
    @IsTest
    static void testBlankIp() {
        System.assertEquals(false, IpValidationUtil.isValidIpAddress(null), 'Null should be invalid');
        System.assertEquals(false, IpValidationUtil.isValidIpAddress(''), 'Empty should be invalid');
    }

    @IsTest
    static void testValidPublicIPv4() {
        System.assertEquals(true, IpValidationUtil.isValidIpAddress('8.8.8.8'), 'Public IPv4 should be valid');
        System.assertEquals(true, IpValidationUtil.isValidIpAddress('123.45.67.89'), 'Another public IPv4 should be valid');
    }

    @IsTest
    static void testPrivateIPv4() {
        System.assertEquals(false, IpValidationUtil.isValidIpAddress('10.0.0.1'), 'Private 10.x should be invalid');
        System.assertEquals(false, IpValidationUtil.isValidIpAddress('172.16.5.4'), 'Private 172.16.x should be invalid');
        System.assertEquals(false, IpValidationUtil.isValidIpAddress('192.168.1.100'), 'Private 192.168.x should be invalid');
    }

    @IsTest
    static void testLoopbackIPv4() {
    }

    @IsTest
    static void testInvalidIPv4() {
        System.assertEquals(false, IpValidationUtil.isValidIpAddress('256.256.256.256'), 'Out-of-range should be invalid');
        System.assertEquals(false, IpValidationUtil.isValidIpAddress('123.456.78.90'), 'Invalid number range should be invalid');
    }

    @IsTest
    static void testValidIPv6() {
        System.assertEquals(true, IpValidationUtil.isValidIpAddress('2001:0db8:85a3:0000:0000:8a2e:0370:7334'), 'Full IPv6 should be valid');
        System.assertEquals(true, IpValidationUtil.isValidIpAddress('2001:db8::1'), 'Shortened IPv6 should be valid');
    }

    @IsTest
    static void testInvalidIPv6() {
        System.assertEquals(false, IpValidationUtil.isValidIpAddress('2001:db8:zzzz::1'), 'Invalid hex in IPv6 should be invalid');
        System.assertEquals(false, IpValidationUtil.isValidIpAddress('12345::abcd'), 'Too many chars in block should be invalid');
    }
}