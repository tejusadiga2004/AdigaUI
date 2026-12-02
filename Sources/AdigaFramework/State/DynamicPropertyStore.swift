import AdigaFoundation

/// Element-side storage for a component's `@State` values and `ObservableModel` subscriptions.
/// Owned by `ComponentElement` (Design §4.7, E5-S2, E5-S3). Framework use only.
///
/// - Mount: the widget's own boxes become the persistent storage. The element becomes their owner.
/// - Update: the new widget's boxes forward to the persistent storage, so its initial values are ignored.
/// - Observed models: the element subscribes to each model its widget stores, and drops subscriptions
///   for models the widget no longer stores.
/// - Unmount: owners are cleared and every subscription is removed, so no observer outlives the element.
@MainActor
internal final class DynamicPropertyStore {
    private var storage: [any DynamicBox] = []
    private var installed = false

    /// The persistent boxes, in declaration order. Empty before mount and after unmount.
    var boxes: [any DynamicBox] { storage }
    private var subscriptions: [ObjectIdentifier: ModelSubscription] = [:]

    /// Installs or updates storage for `widget`. Call on mount and on every update, before building.
    func adopt(_ widget: any Widget, owner: Element) {
        let properties = dynamicProperties(of: widget)
        if installed {
            precondition(properties.count == storage.count, "Widget update changed its @State count")
            for (property, persistent) in zip(properties, storage) {
                property.dynamicBox.forward(to: persistent)
            }
        } else {
            storage = properties.map { $0.dynamicBox.root }
            for box in storage {
                box.owner = owner
            }
            installed = true
            owner.owner?.restoration?.restore(storage, into: owner)
        }
        subscribe(to: observableModels(of: widget), owner: owner)
    }

    /// Releases storage and removes every model subscription. Call on unmount.
    func release() {
        for box in storage {
            box.owner = nil
        }
        storage = []
        installed = false
        for subscription in subscriptions.values {
            subscription.model.changeNotifier.removeListener(subscription.listener)
        }
        subscriptions = [:]
    }

    /// Makes the subscriptions match `models`. Kept models keep their listener.
    private func subscribe(to models: [any ObservableModel], owner: Element) {
        var wanted: [ObjectIdentifier: any ObservableModel] = [:]
        for model in models {
            wanted[ObjectIdentifier(model)] = model
        }

        for (id, subscription) in subscriptions where wanted[id] == nil {
            subscription.model.changeNotifier.removeListener(subscription.listener)
        }

        var next: [ObjectIdentifier: ModelSubscription] = [:]
        for (id, model) in wanted {
            if let existing = subscriptions[id] {
                next[id] = existing
                continue
            }
            // The listener holds the element weakly, so the model never keeps an element alive.
            let listener = model.changeNotifier.addListener { [weak owner] in
                owner?.markNeedsBuild()
            }
            next[id] = ModelSubscription(model: model, listener: listener)
        }
        subscriptions = next
    }

    private struct ModelSubscription {
        let model: any ObservableModel
        let listener: ChangeNotifier.ListenerID
    }
}
