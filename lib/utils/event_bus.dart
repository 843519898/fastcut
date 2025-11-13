import 'dart:async';

class EventBus {
  // 单例模式
  static final EventBus _instance = EventBus._internal();
  factory EventBus() => _instance;
  EventBus._internal();

  // 保存事件订阅者队列，key:事件名(id)，value: 对应事件的订阅者队列
  final _streamControllers = <String, StreamController>{};

  // 添加订阅者
  StreamSubscription<T> on<T>(String eventName, void Function(T event) onData) {
    StreamController<T>? controller = _streamControllers[eventName] as StreamController<T>?;
    if (controller == null) {
      controller = StreamController<T>.broadcast();
      _streamControllers[eventName] = controller;
    }
    return controller.stream.listen(onData);
  }

  // 发送事件
  void emit(String eventName, dynamic event) {
    var controller = _streamControllers[eventName];
    if (controller != null) {
      controller.add(event);
    }
  }

  // 移除订阅者
  void off(String eventName) {
    var controller = _streamControllers.remove(eventName);
    if (controller != null) {
      controller.close();
    }
  }

  // 销毁
  void dispose() {
    for (var controller in _streamControllers.values) {
      controller.close();
    }
    _streamControllers.clear();
  }
} 