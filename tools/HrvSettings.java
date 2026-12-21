import com.garmin.monkeybrains.serialization.Serializer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.HashMap;

// Sideloaded faces can't use the Connect IQ Store settings editor.
class HrvSettings {
    public static void main(String[] args) throws Exception {
        var key = System.console().readPassword("Garmin Connect Personal API key (hidden): ");
        if (key == null || new String(key).isBlank()) {
            return;
        }
        var settings = new HashMap<String, String>();
        settings.put("garminApiKey", new String(key).strip());
        var file = Files.createTempFile(Path.of("bin"), "HammaGarmin", ".SET");
        Files.write(file, Serializer.serialize(settings));
        Files.move(file, Path.of("bin/HammaGarmin.SET"), StandardCopyOption.REPLACE_EXISTING);
        System.out.println("Created bin/HammaGarmin.SET. Keep this file private.");
        System.out.println("Copy it to GARMIN/APPS/SETTINGS on the watch after installing HammaGarmin.prg.");
    }
}
