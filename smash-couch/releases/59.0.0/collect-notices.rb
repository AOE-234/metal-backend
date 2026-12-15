require 'rexml/document'
require 'json'
require 'fileutils'
assets=JSON.parse(File.read('public-source/src/Ryujinx/obj/project.assets.json'))
list=assets['targets'].find{|k,v|k.end_with?('/osx-arm64')}[1]
File.open('notices/Dependencies.txt','w') do |out|
 out.puts "Package credits from the build. Some packages are build-time tools or support other platforms.\n"
 list.each do |id,info|
  next if info['type']!='package'
  name,version=id.downcase.split('/')
  dir="packages/#{name}/#{version}"
  file=Dir[dir+'/*.nuspec'].first
  next unless file
  doc=REXML::Document.new(File.read(file).sub(/^\uFEFF/,''))
  m=doc.root.elements['metadata']
  license=m.elements['license']&.text || m.elements['licenseUrl']&.text || 'See project notices'
  out.puts [id,m.elements['authors']&.text,m.elements['copyright']&.text,license,m.elements['projectUrl']&.text].compact.join(' — ')
  next if name.start_with?('microsoft.','system.','runtime.','humanizer.core.')
  puts "#{id} #{license}" unless ['MIT','Apache-2.0','BSD-3-Clause'].include? license
  Dir[dir+'/*'].select{|p|File.file?(p)&&File.basename(p).match?(/^(license|thirdpartynotices|copyright)(\.txt|\.md)?$/i)}.each{|p|FileUtils.cp(p,"notices/#{name}-#{File.basename(p)}.txt")}
 end
end
