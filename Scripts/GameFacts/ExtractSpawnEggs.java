import com.google.gson.JsonObject;
import java.util.TreeMap;
import net.minecraft.core.Holder;
import net.minecraft.core.component.DataComponents;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.world.item.SpawnEggItem;

/** Uses the game's entity-data lookup after item prototype components have been bound. */
final class ExtractSpawnEggs {
    static JsonObject extract() {
        var eggs = new TreeMap<String, String>();
        for (var entity : BuiltInRegistries.ENTITY_TYPE) {
            String id = BuiltInRegistries.ENTITY_TYPE.getKey(entity).toString();
            // SpawnEggItem.byId's lookup without its findAny: since 26.4 boat and minecart items
            // also carry their entity's data, so only SpawnEggItem matches are eggs.
            var found = BuiltInRegistries.ITEM.componentLookup()
                .findMatching(DataComponents.ENTITY_DATA, data -> data.type() == entity)
                .map(Holder::value).filter(item -> item instanceof SpawnEggItem).toList();
            if (found.isEmpty()) continue;
            if (found.size() > 1) throw new IllegalStateException("Several spawn eggs for " + id);
            var direct = SpawnEggItem.byId(entity).map(Holder::value).orElse(null);
            if (direct instanceof SpawnEggItem && direct != found.get(0)) {
                throw new IllegalStateException("SpawnEggItem.byId disagrees for " + id);
            }
            eggs.put(id, BuiltInRegistries.ITEM.getKey(found.get(0)).toString());
        }
        if (eggs.isEmpty()) throw new IllegalStateException("No spawn-egg relationships found");
        var result = new JsonObject();
        eggs.forEach(result::addProperty);
        return result;
    }
}
