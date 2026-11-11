class DefaultFormBuilder < ActionView::Helpers::FormBuilder
  include ActionView::Helpers::TagHelper
  helpers = field_helpers +
            %w{date_select datetime_select time_select} +
            %w{collection_select select country_select time_zone_select} -
            %w{hidden_field label fields_for} # Don't decorate these
  custom_params = %w(description label label_after wrapper label_class field_value)
  helpers.each do |name|
    define_method(name) do |field, *args|
      options = if name.to_s == "select"
        args.last.is_a?(Hash) ? args.last : {}
      elsif args[-2].is_a?(Hash)
        args.pop
      elsif args.last.is_a?(Hash)
        args.last
      else
        args.reverse.detect{|a| a.is_a?(Hash)} || {}
      end
      options = options.clone
      options[:field_name] = name
      if name == 'radio_button'
        options[:field_value] = args[0]
      end
      if %w(text_field file_field).include?(name.to_s)
        css_class = options[:class] || []
        css_class = [css_class, 'text'].flatten.uniq.join(' ') if name.to_s == "text_field"
        css_class = [css_class, 'file'].flatten.uniq.join(' ') if name.to_s == "file_field"
        args << {} unless args.last.is_a?(Hash)
        args.last[:class] = css_class
        options[:wrapper] ||= {}
        options[:wrapper][:class] = "#{options[:wrapper][:class]} #{name}".strip
      end
      args.each_with_index do |a,i|
        custom_params.each do |p|
          args[i].delete(p.to_sym) if a.is_a?(Hash)
        end
      end
      content = super(field, *args)
      form_field(field, content, options)
    end
  end
  

  
  # Override to get better attrs in there
  
 def time_zone_select(method, priority_zones = nil, options = {}, html_options = {})
  options = options.dup
  html_options = html_options.dup
  
  html_options[:class] = [
    html_options[:class],
    "time_zone_select"
  ].compact.join(" ").strip

  model = options.delete(:model) || ActiveSupport::TimeZone
  selected = options.delete(:selected)

  selected ||= object.public_send(method) if object && object.respond_to?(method)

  zones = model.all

  if priority_zones.is_a?(Regexp)
    priority_zones = zones.select { |zone| zone =~ priority_zones }
  end

  priority_zones = Array(priority_zones).compact

  build_option = lambda do |zone|
    attrs = {
      value: zone.name,
      selected: selected.to_s == zone.name,
      "data-time-zone-abbr": zone.tzinfo.current_period.abbreviation.to_s,
      "data-time-zone-tzname": zone.tzinfo.name,
      "data-time-zone-offset": zone.utc_offset,
      "data-time-zone-formatted-offset": zone.formatted_offset
    }

    @template.content_tag(:option, zone.to_s, attrs)
  end

  option_tags = ActiveSupport::SafeBuffer.new

  if priority_zones.any?
    priority_zones.each do |zone|
      option_tags.safe_concat(build_option.call(zone))
    end

    option_tags.safe_concat(
      @template.content_tag(:option, "-------------", value: "", disabled: true)
    )
  end

  (zones - priority_zones).each do |zone|
    option_tags.safe_concat(build_option.call(zone))
  end

  tag = @template.select(
    object_name,
    method,
    option_tags,
    options,
    html_options
  )

  form_field(method, tag, options.merge(html_options))
end

  
  def form_field(field, field_content = nil, options = {}, &block)
    options = field_content if block_given?
    options ||= {}
    wrapper_options = options.delete(:wrapper) || {}
    wrapper_options[:class] = "#{wrapper_options[:class]} field #{field}_field".strip
    content, label_content = '', ''
    
    if options[:label] != false
      label_field = field
      if options[:field_name] == 'radio_button'
        label_field = [label_field, options[:field_value]].compact.join('_').gsub(/\W/, '').downcase
      end
      label_tag = label(label_field, options[:label].to_s.html_safe, :class => options[:label_class], :for => options[:id])
      if options[:required]
        label_tag += content_tag(:span, " *", :class => 'required')
      end
      label_content = content_tag(options[:label_after] ? :span : :div, label_tag, :class => "inlabel")
    end
    
    description = content_tag(:div, options[:description], :class => "description") if options[:description]
    content = "#{content}#{block_given? ? @template.capture(&block) : field_content}"
    
    content = if options[:label_after]
      "#{content} #{label_content} #{description}"
    elsif options[:description_after]
      "#{label_content} #{content} #{description}"
    else
      "#{label_content} #{description} #{content}"
    end
    
    @template.content_tag(:div, content.html_safe, wrapper_options)
  end
  
end
