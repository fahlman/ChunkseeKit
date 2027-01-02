import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.google.gson.JsonPrimitive;
import com.mojang.datafixers.DSL;
import com.mojang.datafixers.DataFix;
import com.mojang.datafixers.DataFixUtils;
import com.mojang.serialization.Dynamic;
import com.mojang.serialization.JsonOps;
import java.io.BufferedReader;
import java.io.FileDescriptor;
import java.io.FileOutputStream;
import java.io.InputStreamReader;
import java.io.PrintStream;
import java.lang.classfile.ClassFile;
import java.lang.classfile.Instruction;
import java.lang.classfile.instruction.ConstantInstruction;
import java.lang.classfile.instruction.InvokeDynamicInstruction;
import java.lang.classfile.instruction.InvokeInstruction;
import java.lang.classfile.instruction.LoadInstruction;
import java.lang.classfile.instruction.StoreInstruction;
import java.lang.constant.DirectMethodHandleDesc;
import java.lang.invoke.MethodType;
import java.nio.charset.StandardCharsets;
import java.util.List;
import net.minecraft.SharedConstants;
import net.minecraft.nbt.NbtOps;
import net.minecraft.nbt.TagParser;
import net.minecraft.server.Bootstrap;
import net.minecraft.util.datafix.DataFixers;
import net.minecraft.util.datafix.fixes.References;

/**
 * Asks Minecraft's own code for the Swift that starts this: a line of JSON for each question, and one for its reply.
 * What to ask, made-up saves, checks and conclusions belong in Swift. See README.md.
 */
public final class AskMinecraft {
    public static void main(String[] arguments) throws Exception {
        // Standard output has replies only. The game's own output goes to the log, so this comes before any of its classes starts.
        var replies = new PrintStream(new FileOutputStream(FileDescriptor.out), true, StandardCharsets.UTF_8);
        System.setOut(System.err);
        SharedConstants.tryDetectVersion();
        Bootstrap.bootStrap();
        var questions = new BufferedReader(new InputStreamReader(System.in, StandardCharsets.UTF_8));
        for (var line = questions.readLine(); line != null; line = questions.readLine()) {
            var question = JsonParser.parseString(line).getAsJsonObject();
            var reply = new JsonObject();
            reply.add("number", question.get("number"));
            try {
                reply.add("answer", answer(question));
            } catch (Exception | LinkageError problem) {
                problem.printStackTrace();
                reply.addProperty("problem", problem.toString());
            }
            replies.println(reply);
        }
        // The game's own threads don't keep this alive.
        System.exit(0);
    }

    private static JsonElement answer(JsonObject question) throws Exception {
        return switch (question.get("ask").getAsString()) {
            case "value" -> value(type(question.get("class").getAsString()), question.getAsJsonArray("fields"));
            case "code" -> code(question.getAsJsonObject("method"));
            case "steps" -> steps();
            case "upgrade" -> upgrade(question);
            default -> throw new IllegalArgumentException("Not a kind of question");
        };
    }

    /** Only classes of the game and of Mojang's libraries. */
    private static Class<?> type(String name) throws ClassNotFoundException {
        if (!name.startsWith("net.minecraft.") && !name.startsWith("com.mojang.")) {
            throw new IllegalArgumentException("Not one of the game's classes: " + name);
        }
        return Class.forName(name, false, AskMinecraft.class.getClassLoader());
    }

    /** What the first field, a static one, holds, or a field of the object there, and so on. */
    private static JsonPrimitive value(Class<?> type, JsonArray names) throws Exception {
        Object value = null;
        for (var name : names) {
            var field = (value == null ? type : type(value.getClass().getName())).getDeclaredField(name.getAsString());
            field.setAccessible(true);
            value = field.get(value);
            if (value == null) throw new IllegalArgumentException("Nothing is in " + field);
        }
        return primitive(value);
    }

    /** A float becomes the double with exactly its value. Its own text stands for another double. */
    private static JsonPrimitive primitive(Object value) {
        return switch (value) {
            case Float number -> new JsonPrimitive(number.doubleValue());
            case Number number -> new JsonPrimitive(number);
            case String text -> new JsonPrimitive(text);
            case Boolean flag -> new JsonPrimitive(flag);
            case null, default -> throw new IllegalArgumentException("Not a number, text or flag: " + value);
        };
    }

    private static JsonObject code(JsonObject asked) throws Exception {
        var type = type(asked.get("class").getAsString());
        String name = asked.get("name").getAsString(), descriptor = asked.get("descriptor").getAsString();
        byte[] file;
        try (var stream = type.getResourceAsStream("/" + type.getName().replace('.', '/') + ".class")) {
            file = stream.readAllBytes();
        }
        var model = ClassFile.of().parse(file);
        var found = model.methods().stream()
            .filter(m -> m.methodName().equalsString(name) && m.methodType().equalsString(descriptor)).toList();
        if (found.size() != 1) throw new NoSuchMethodException(type.getName() + "." + name + descriptor);
        var instructions = new JsonArray();
        for (var element : found.getFirst().code().orElseThrow()) {
            if (element instanceof Instruction instruction) instructions.add(instruction(instruction));
        }
        var answer = new JsonObject();
        answer.add("method", method(model.thisClass().asInternalName(), found.getFirst().methodName().stringValue(),
            found.getFirst().methodType().stringValue()));
        answer.add("instructions", instructions);
        return answer;
    }

    private static JsonObject instruction(Instruction instruction) {
        var answer = new JsonObject();
        answer.addProperty("name", instruction.opcode().name());
        switch (instruction) {
            case LoadInstruction load -> answer.addProperty("variable", load.slot());
            case StoreInstruction store -> answer.addProperty("variable", store.slot());
            case ConstantInstruction load when load.constantValue() instanceof Number || load.constantValue() instanceof String -> {
                Object constant = load.constantValue();
                answer.add("constant", primitive(constant));
                // The primitive type for a number, such as int for an Integer.
                answer.addProperty("constantType", MethodType.methodType(constant.getClass()).unwrap().returnType().getName());
            }
            case InvokeInstruction call ->
                answer.add("method", method(call.owner().asInternalName(), call.name().stringValue(), call.type().stringValue()));
            // For a function made from another method, that method.
            case InvokeDynamicInstruction made when made.bootstrapMethod().owner().displayName().equals("LambdaMetafactory")
                    && made.bootstrapArgs().get(1) instanceof DirectMethodHandleDesc target -> {
                var owner = target.owner().descriptorString();
                answer.add("method", method(owner.substring(1, owner.length() - 1), target.methodName(), target.lookupDescriptor()));
            }
            default -> { }
        }
        return answer;
    }

    private static JsonObject method(String internalOwner, String name, String descriptor) {
        var method = new JsonObject();
        method.addProperty("class", internalOwner.replace('/', '.'));
        method.addProperty("name", name);
        method.addProperty("descriptor", descriptor);
        return method;
    }

    private static JsonArray steps() throws Exception {
        var fixer = DataFixers.getDataFixer();
        var list = fixer.getClass().getDeclaredField("globalList");
        list.setAccessible(true);
        var steps = new JsonArray();
        for (var step : (List<?>) list.get(fixer)) {
            int key = ((DataFix) step).getVersionKey();
            var answer = new JsonObject();
            answer.addProperty("class", step.getClass().getName());
            answer.addProperty("version", DataFixUtils.getVersion(key));
            answer.addProperty("part", DataFixUtils.getSubVersion(key));
            steps.add(answer);
        }
        return steps;
    }

    private static JsonElement upgrade(JsonObject question) throws Exception {
        var type = (DSL.TypeReference) References.class.getField(question.get("type").getAsString()).get(null);
        var save = TagParser.parseCompoundFully(question.get("save").getAsString());
        return DataFixers.getDataFixer().update(type, new Dynamic<>(NbtOps.INSTANCE, save),
            question.get("from").getAsInt(), question.get("to").getAsInt()).convert(JsonOps.INSTANCE).getValue();
    }
}
