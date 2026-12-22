#!/usr/bin/env python3
"""Generate a complete AgentSlack.xcodeproj/project.pbxproj from source files."""

from __future__ import annotations

import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP_DIR = ROOT / "AgentSlack"
TEST_DIR = ROOT / "AgentSlackTests"
OUT = ROOT / "AgentSlack.xcodeproj" / "project.pbxproj"


def uid(name: str) -> str:
    digest = hashlib.md5(name.encode("utf-8")).hexdigest().upper()
    return digest[:24]


def collect_swift(directory: Path) -> list[Path]:
    return sorted(p for p in directory.rglob("*.swift") if p.is_file())


def main() -> None:
    app_sources = collect_swift(APP_DIR)
    test_sources = collect_swift(TEST_DIR)

    objects: list[str] = []

    def add(text: str) -> None:
        objects.append(text)

    project_id = uid("project")
    app_target = uid("target-app")
    test_target = uid("target-tests")
    app_product = uid("product-app")
    test_product = uid("product-tests")
    main_group = uid("group-main")
    app_group = uid("group-app")
    test_group = uid("group-tests")
    products_group = uid("group-products")
    app_sources_phase = uid("phase-app-sources")
    app_frameworks_phase = uid("phase-app-frameworks")
    app_resources_phase = uid("phase-app-resources")
    test_sources_phase = uid("phase-test-sources")
    test_frameworks_phase = uid("phase-test-frameworks")
    test_resources_phase = uid("phase-test-resources")
    project_configs = uid("configlist-project")
    app_configs = uid("configlist-app")
    test_configs = uid("configlist-tests")
    project_debug = uid("config-project-debug")
    project_release = uid("config-project-release")
    app_debug = uid("config-app-debug")
    app_release = uid("config-app-release")
    test_debug = uid("config-test-debug")
    test_release = uid("config-test-release")
    assets_ref = uid("file-assets")
    assets_build = uid("build-assets")
    info_ref = uid("file-info")
    container_proxy = uid("proxy-tests")
    target_dependency = uid("dep-tests")

    # File refs and build files
    app_file_refs: list[tuple[str, str, Path]] = []
    test_file_refs: list[tuple[str, str, Path]] = []

    for path in app_sources:
        rel = path.relative_to(ROOT).as_posix()
        file_id = uid("file-" + rel)
        build_id = uid("build-" + rel)
        app_file_refs.append((file_id, build_id, path))
        add(
            f"\t\t{file_id} /* {path.name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {path.name}; sourceTree = \"<group>\"; }};"
        )
        add(
            f"\t\t{build_id} /* {path.name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {path.name} */; }};"
        )

    for path in test_sources:
        rel = path.relative_to(ROOT).as_posix()
        file_id = uid("file-" + rel)
        build_id = uid("build-" + rel)
        test_file_refs.append((file_id, build_id, path))
        add(
            f"\t\t{file_id} /* {path.name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {path.name}; sourceTree = \"<group>\"; }};"
        )
        add(
            f"\t\t{build_id} /* {path.name} in Sources */ = {{isa = PBXBuildFile; fileRef = {file_id} /* {path.name} */; }};"
        )

    add(
        f"\t\t{assets_ref} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = \"<group>\"; }};"
    )
    add(
        f"\t\t{assets_build} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {assets_ref} /* Assets.xcassets */; }};"
    )
    add(
        f"\t\t{info_ref} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = \"<group>\"; }};"
    )
    add(
        f"\t\t{app_product} /* AgentSlack.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = AgentSlack.app; sourceTree = BUILT_PRODUCTS_DIR; }};"
    )
    add(
        f"\t\t{test_product} /* AgentSlackTests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = AgentSlackTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};"
    )

    # Nested groups matching folders
    folder_groups: dict[str, str] = {"": app_group}
    subgroup_ids: dict[str, list[str]] = {"": []}

    def ensure_group(rel_dir: str) -> str:
        if rel_dir in folder_groups:
            return folder_groups[rel_dir]
        parent = str(Path(rel_dir).parent)
        if parent == ".":
            parent = ""
        parent_id = ensure_group(parent)
        group_id = uid("group-" + rel_dir)
        folder_groups[rel_dir] = group_id
        subgroup_ids.setdefault(rel_dir, [])
        subgroup_ids.setdefault(parent, []).append(group_id)
        return group_id

    files_in_group: dict[str, list[str]] = {"": []}
    for file_id, _, path in app_file_refs:
        rel_dir = path.parent.relative_to(APP_DIR).as_posix()
        if rel_dir == ".":
            rel_dir = ""
        ensure_group(rel_dir)
        files_in_group.setdefault(rel_dir, []).append(file_id)

    files_in_group.setdefault("", []).extend([assets_ref, info_ref])

    # Emit folder groups
    for rel_dir, group_id in sorted(folder_groups.items(), key=lambda item: item[0].count("/"), reverse=True):
        children = []
        for child_group in subgroup_ids.get(rel_dir, []):
            children.append(child_group)
        for file_id in files_in_group.get(rel_dir, []):
            children.append(file_id)
        children_txt = "\n".join(f"\t\t\t\t{child}," for child in children)
        if rel_dir == "":
            add(
                f"""\t\t{group_id} /* AgentSlack */ = {{
			isa = PBXGroup;
			children = (
{children_txt}
			);
			path = AgentSlack;
			sourceTree = "<group>";
		}};"""
            )
        else:
            name = Path(rel_dir).name
            add(
                f"""\t\t{group_id} /* {name} */ = {{
			isa = PBXGroup;
			children = (
{children_txt}
			);
			path = {name};
			sourceTree = "<group>";
		}};"""
            )

    test_children = "\n".join(f"\t\t\t\t{file_id} /* {path.name} */," for file_id, _, path in test_file_refs)
    add(
        f"""\t\t{test_group} /* AgentSlackTests */ = {{
			isa = PBXGroup;
			children = (
{test_children}
			);
			path = AgentSlackTests;
			sourceTree = "<group>";
		}};"""
    )
    add(
        f"""\t\t{products_group} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{app_product} /* AgentSlack.app */,
				{test_product} /* AgentSlackTests.xctest */,
			);
			name = Products;
			sourceTree = "<group>";
		}};"""
    )
    add(
        f"""\t\t{main_group} = {{
			isa = PBXGroup;
			children = (
				{app_group} /* AgentSlack */,
				{test_group} /* AgentSlackTests */,
				{products_group} /* Products */,
			);
			sourceTree = "<group>";
		}};"""
    )

    app_source_lines = "\n".join(
        f"\t\t\t\t{build_id} /* {path.name} in Sources */," for _, build_id, path in app_file_refs
    )
    test_source_lines = "\n".join(
        f"\t\t\t\t{build_id} /* {path.name} in Sources */," for _, build_id, path in test_file_refs
    )

    add(
        f"""\t\t{app_sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{app_source_lines}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};"""
    )
    add(
        f"""\t\t{test_sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{test_source_lines}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};"""
    )
    add(
        f"""\t\t{app_frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};"""
    )
    add(
        f"""\t\t{test_frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};"""
    )
    add(
        f"""\t\t{app_resources_phase} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{assets_build} /* Assets.xcassets in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};"""
    )
    add(
        f"""\t\t{test_resources_phase} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};"""
    )

    add(
        f"""\t\t{container_proxy} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {project_id} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {app_target};
			remoteInfo = AgentSlack;
		}};"""
    )
    add(
        f"""\t\t{target_dependency} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {app_target} /* AgentSlack */;
			targetProxy = {container_proxy} /* PBXContainerItemProxy */;
		}};"""
    )

    add(
        f"""\t\t{app_target} /* AgentSlack */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {app_configs} /* Build configuration list for PBXNativeTarget "AgentSlack" */;
			buildPhases = (
				{app_sources_phase} /* Sources */,
				{app_frameworks_phase} /* Frameworks */,
				{app_resources_phase} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = AgentSlack;
			productName = AgentSlack;
			productReference = {app_product} /* AgentSlack.app */;
			productType = "com.apple.product-type.application";
		}};"""
    )
    add(
        f"""\t\t{test_target} /* AgentSlackTests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {test_configs} /* Build configuration list for PBXNativeTarget "AgentSlackTests" */;
			buildPhases = (
				{test_sources_phase} /* Sources */,
				{test_frameworks_phase} /* Frameworks */,
				{test_resources_phase} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
				{target_dependency} /* PBXTargetDependency */,
			);
			name = AgentSlackTests;
			productName = AgentSlackTests;
			productReference = {test_product} /* AgentSlackTests.xctest */;
			productType = "com.apple.product-type.bundle.unit-test";
		}};"""
    )

    add(
        f"""\t\t{project_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1500;
				LastUpgradeCheck = 1500;
				TargetAttributes = {{
					{app_target} = {{
						CreatedOnToolsVersion = 15.0;
					}};
					{test_target} = {{
						CreatedOnToolsVersion = 15.0;
						TestTargetID = {app_target};
					}};
				}};
			}};
			buildConfigurationList = {project_configs} /* Build configuration list for PBXProject "AgentSlack" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = {main_group};
			productRefGroup = {products_group} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{app_target} /* AgentSlack */,
				{test_target} /* AgentSlackTests */,
			);
		}};"""
    )

    project_common = """
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				GCC_NO_COMMON_BLOCKS = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				SDKROOT = iphoneos;
				SWIFT_VERSION = 5.9;
"""
    add(
        f"""\t\t{project_debug} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{project_common}
				ENABLE_TESTABILITY = YES;
				GCC_DYNAMIC_NO_PIC = NO;
				GCC_OPTIMIZATION_LEVEL = 0;
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				ONLY_ACTIVE_ARCH = YES;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
			}};
			name = Debug;
		}};"""
    )
    add(
        f"""\t\t{project_release} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{project_common}
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				SWIFT_COMPILATION_MODE = wholemodule;
				VALIDATE_PRODUCT = YES;
			}};
			name = Release;
		}};"""
    )

    app_settings = """
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = "";
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = YES;
				INFOPLIST_FILE = AgentSlack/Info.plist;
				INFOPLIST_KEY_CFBundleDisplayName = AgentSlack;
				INFOPLIST_KEY_LSApplicationCategoryType = "public.app-category.productivity";
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				INFOPLIST_KEY_UILaunchScreen_Generation = YES;
				INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.agentslack.app;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.9;
				TARGETED_DEVICE_FAMILY = "1,2";
"""
    add(
        f"""\t\t{app_debug} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{app_settings}
			}};
			name = Debug;
		}};"""
    )
    add(
        f"""\t\t{app_release} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{app_settings}
			}};
			name = Release;
		}};"""
    )

    test_settings = """
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.agentslack.app.tests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SWIFT_VERSION = 5.9;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/AgentSlack.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/AgentSlack";
"""
    add(
        f"""\t\t{test_debug} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{test_settings}
			}};
			name = Debug;
		}};"""
    )
    add(
        f"""\t\t{test_release} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{test_settings}
			}};
			name = Release;
		}};"""
    )

    def config_list(list_id: str, debug_id: str, release_id: str, label: str) -> str:
        return f"""\t\t{list_id} /* Build configuration list for {label} */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{debug_id} /* Debug */,
				{release_id} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};"""

    add(config_list(project_configs, project_debug, project_release, 'PBXProject "AgentSlack"'))
    add(config_list(app_configs, app_debug, app_release, 'PBXNativeTarget "AgentSlack"'))
    add(config_list(test_configs, test_debug, test_release, 'PBXNativeTarget "AgentSlackTests"'))

    body = "\n".join(objects)
    pbx = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{
{body}
	}};
	rootObject = {project_id} /* Project object */;
}}
"""
    OUT.write_text(pbx)
    print(f"Wrote {OUT} with {len(app_sources)} app sources and {len(test_sources)} tests")


if __name__ == "__main__":
    main()
