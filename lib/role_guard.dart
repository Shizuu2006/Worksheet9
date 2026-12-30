enum KosAction {
  browse,
  viewDetails,
  myKos,
  addKos,
  editKos,
  deleteKos,
  manageData,
}

class RoleGuard {
  const RoleGuard._();

  static Set<KosAction> actionsFor(String role) {
    return switch (role) {
      'seeker' => const {KosAction.browse, KosAction.viewDetails},
      'owner' => const {
        KosAction.browse,
        KosAction.viewDetails,
        KosAction.myKos,
        KosAction.addKos,
        KosAction.editKos,
        KosAction.deleteKos,
      },
      'admin' => const {
        KosAction.browse,
        KosAction.viewDetails,
        KosAction.manageData,
      },
      _ => const {},
    };
  }

  static bool canAccess(String role, KosAction action) {
    return actionsFor(role).contains(action);
  }

  static bool canEditKos({
    required String role,
    required String ownerId,
    required String userId,
  }) {
    return role == 'admin' || (role == 'owner' && ownerId == userId);
  }

  static bool canDeleteKos({
    required String role,
    required String ownerId,
    required String userId,
  }) {
    return canEditKos(role: role, ownerId: ownerId, userId: userId);
  }
}
