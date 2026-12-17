import type { Card, Group } from "../model";
import { builtinCharacterPresets, builtinGroupPresets } from "../default-character";
import { createCharacterDraft, createGroupDraft, readCharacter } from "../drafts";
import { uuid } from "../identity";
import { CharacterStorage, recordPrefix } from "./preferences";
import { storedValue } from "./records";
import { createMemorySpace } from "./state";

const PRESETS_VERSION = 1;
const PRESETS_VERSION_KEY = "builtinPresetsVersion";

/** Seeds built-in character presets and groups idempotently once per installation. */
export async function seedBuiltinPresets(storage: CharacterStorage, directory: string): Promise<void> {
  const metadata = await storage.metadata.data();
  if (metadata.get(PRESETS_VERSION_KEY) === PRESETS_VERSION) return;

  const cardsSnapshot = await storage.configuration.cards.data();
  const existingCards = new Map<string, Card>();
  for (const [key, value] of cardsSnapshot.entries()) {
    if (!key.startsWith(recordPrefix)) continue;
    const card = readCharacter(value, key.slice(recordPrefix.length));
    existingCards.set(card.name, card);
  }

  const now = Date.now();
  const createdCards: Card[] = [];
  for (const preset of builtinCharacterPresets) {
    if (existingCards.has(preset.name)) continue;
    const card: Card = {
      ...createCharacterDraft(),
      id: uuid(),
      name: preset.name,
      description: preset.description,
      characterSetting: preset.characterSetting,
      otherContentChat: preset.otherContentChat,
      createdAt: now,
      updatedAt: now,
    };
    existingCards.set(card.name, card);
    createdCards.push(card);
  }

  if (createdCards.length > 0) {
    await storage.configuration.cards.edit(preferences => {
      for (const card of createdCards) {
        preferences.set(recordPrefix + card.id, storedValue(card));
      }
    });
    for (const card of createdCards) {
      const ownerKey = "character:" + card.id;
      const space = createMemorySpace(ownerKey);
      const { memories, links, chunks, candidates, embeddings, ...ownerMeta } = space;
      const existingOwner = await storage.memory.get("owners", ownerKey);
      if (existingOwner === null) {
        await storage.memory.commit([{ op: "put", collection: "owners", key: ownerKey, value: storedValue(ownerMeta), expectedVersion: null }]);
      }
      const docPath = directory + "/" + space.userDocumentPath;
      const exists = await Tools.Files.exists(docPath);
      if (!exists.exists) {
        await Tools.Files.mkdir(docPath.slice(0, docPath.lastIndexOf("/")), true);
        await Tools.Files.write(docPath, "", false);
      }
    }
  }

  const groupsSnapshot = await storage.configuration.groups.data();
  const existingGroupNames = new Set<string>();
  for (const [key, value] of groupsSnapshot.entries()) {
    if (!key.startsWith(recordPrefix)) continue;
    if (value !== null && typeof value === "object" && "name" in value && typeof value.name === "string") {
      existingGroupNames.add(value.name);
    }
  }

  const createdGroups: Group[] = [];
  for (const preset of builtinGroupPresets) {
    if (existingGroupNames.has(preset.name)) continue;
    const members = preset.memberNames
      .map(name => existingCards.get(name))
      .filter((card): card is Card => card !== undefined)
      .map((card, index) => ({ characterCardId: card.id, orderIndex: index }));
    if (members.length === 0) continue;
    createdGroups.push({
      ...createGroupDraft(),
      id: uuid(),
      name: preset.name,
      description: preset.description,
      members,
      createdAt: now,
      updatedAt: now,
    });
  }

  if (createdGroups.length > 0) {
    await storage.configuration.groups.edit(preferences => {
      for (const group of createdGroups) {
        preferences.set(recordPrefix + group.id, storedValue(group));
      }
    });
  }

  await storage.metadata.edit(preferences => {
    preferences.set(PRESETS_VERSION_KEY, PRESETS_VERSION);
  });
}
