// SPDX-License-Identifier: MIT
// TC-SDK-028. Pass a fresh Java-produced W3C parent into a native COBOL host.
import java.security.SecureRandom;
import java.util.HexFormat;
public final class Parent {
    public static void main(String[] args) {
        var random = new SecureRandom();
        byte[] bytes = new byte[24];
        random.nextBytes(bytes);
        String ids = HexFormat.of().formatHex(bytes);
        System.out.print("00-" + ids.substring(0,32) + "-" + ids.substring(32));
    }
}
