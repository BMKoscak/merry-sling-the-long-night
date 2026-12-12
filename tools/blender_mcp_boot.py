# Boots a GUI Blender with the MCP for Blender addon serving on a chosen port (default 9877).
import bpy, addon_utils, os
PORT = int(os.environ.get("BLENDER_MCP_PORT", "9877"))
def boot():
    addon_utils.enable("blender_mcp", default_set=True, persistent=True)
    sc = bpy.context.scene
    sc.blendermcp_port = PORT
    bpy.ops.blendermcp.start_server()
    print("MCP_BOOT serving on", PORT, sc.blendermcp_server_running)
    return None
bpy.app.timers.register(boot, first_interval=2.0)
