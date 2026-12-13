# Retire the old namespace rule while preserving the base and other transports.
del(.transports.docker[$registry]) |
reduce ["", "-gnome", "-gnome-nvidia", "-kde", "-kde-nvidia"][] as $suffix (.;
  .transports.docker["\($registry)/\($prefix)\($suffix)"] = [{
    type: "sigstoreSigned",
    keyPath: "/etc/pki/containers/\($prefix).pub",
    signedIdentity: {type: "matchRepository"}
  }]
)
