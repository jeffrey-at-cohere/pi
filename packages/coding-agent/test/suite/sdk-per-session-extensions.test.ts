import { fauxAssistantMessage } from "@earendil-works/pi-ai";
import { afterEach, describe, expect, it } from "vitest";
import {
	createEventBus,
	createExtensionRuntime,
	type ExtensionFactory,
	loadExtensionFromFactory,
} from "../../src/index.ts";
import { createTestResourceLoader } from "../utilities.ts";
import { createHarness, type Harness } from "./harness.ts";

describe("extensions instantiated per session through the public API", () => {
	const harnesses: Harness[] = [];

	afterEach(() => {
		while (harnesses.length > 0) harnesses.pop()?.cleanup();
	});

	it("runs one factory per session, each with its own handlers and state", async () => {
		let instances = 0;
		const turns: string[] = [];
		// One module, imported once; a host would load it from run config.
		const counter: ExtensionFactory = (pi) => {
			const instance = ++instances;
			let seen = 0;
			pi.on("turn_end", async () => {
				seen++;
				turns.push(`instance ${instance}: turn ${seen}`);
			});
		};

		async function session(): Promise<Harness> {
			const runtime = createExtensionRuntime();
			const extension = await loadExtensionFromFactory(counter, process.cwd(), createEventBus(), runtime);
			const harness = await createHarness({
				resourceLoader: createTestResourceLoader({
					extensionsResult: { extensions: [extension], errors: [], runtime },
				}),
			});
			harnesses.push(harness);
			harness.setResponses([fauxAssistantMessage("ok")]);
			return harness;
		}

		const first = await session();
		const second = await session();
		await first.session.prompt("one");
		await second.session.prompt("two");
		first.setResponses([fauxAssistantMessage("again")]);
		await first.session.prompt("three");

		expect(instances).toBe(2);
		expect(turns).toEqual(["instance 1: turn 1", "instance 2: turn 1", "instance 1: turn 2"]);
	});
});
