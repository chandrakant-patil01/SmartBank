public class MaskingUtil {
    public static String maskAccount(String accountNumber) {
        if (String.isBlank(accountNumber)) {
            return '';
        }
        Integer len = accountNumber.length();
        if (len <= 4) {
            return 'XXXX';
        }
        return 'X'.repeat(len - 4) + accountNumber.right(4);
    }
}
