return {
  {
    "petertriho/nvim-scrollbar",
    event = { "BufReadPost", "BufNewFile" },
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
