# Minitest 6 dropped minitest/mock. This swaps one singleton method for the block's duration.
module StubHelpers
  def stub_method(object, name, callable)
    klass = object.singleton_class
    original = klass.instance_method(name) if klass.method_defined?(name, false) || klass.private_method_defined?(name, false)
    klass.define_method(name) { |*args, **kwargs, &blk| callable.call(*args, **kwargs, &blk) }
    yield
  ensure
    klass.remove_method(name)
    klass.define_method(name, original) if original
  end
end
