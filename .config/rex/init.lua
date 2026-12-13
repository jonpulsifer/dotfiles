rex.bind("ctrl+g>ctrl+g", "pane.send_key", { key = "ctrl+g" })
rex.bind("ctrl+g>-", "pane.split", { direction = "down" })
rex.bind("ctrl+g>shift+\\", "pane.split", { direction = "right" })
rex.bind("ctrl+g>shift+'", "client.tab.new")
