return {
  {
    "petertriho/nvim-scrollbar",
    event = { "BufReadPost", "BufNewFile" },
    dependencies = { "kevinhwang91/nvim-hlslens" },
    opts = {
      providers = {
        cursor = true,
        diagnostic = true,
        gitsigns = true,
        search = true,
      },
    },
  },
}
