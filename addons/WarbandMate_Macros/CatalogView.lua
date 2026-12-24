local addonName, ns = ...

-- Compatibility facade: the former catalog view now lives in the common
-- macros tab of the macro module.
ns.CatalogView = ns.CatalogView or {}

function ns.CatalogView.Create(page, ctx)
    return ns.Views.CreateCommon(page, ctx)
end

function ns.CatalogView.Refresh(page, ctx)
    return ns.Views.RefreshCommon(page, ctx)
end
